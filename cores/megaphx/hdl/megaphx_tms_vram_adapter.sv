`default_nettype none

module megaphx_tms_vram_adapter
  import tms34010_pkg::*;
#(
  parameter int unsigned VRAM_ADDR_WIDTH = 18,

  parameter bit          VROW            = 1'b0,

  parameter bit          RBUF            = 1'b1,

  parameter int unsigned SLOT_W          = VROW ? 11 : VRAM_ADDR_WIDTH - 9
)(
  input  logic                    clk,
  input  logic                    rst,

  input  logic                    cycle_req_i,
  input  local_cycle_kind_t       cycle_kind_i,
  input  logic [ADDR_WIDTH-1:0]   cycle_addr_i,
  input  local_word_t             cycle_wdata_i,

  input  local_word_t             cycle_io_rdata_i,
  input  logic [13:0]             cycle_srfaddr_i,
  input  logic [15:0]             cycle_dpytap_i,
  input  logic                    cycle_screen_org_i,
  output local_word_t             cycle_rdata_o,
  output logic                    cycle_ack_o,

  input  logic                    scanout_line_done_i,

  output logic                    screen_refresh_pulse_o,
  output logic [13:0]             screen_refresh_srfaddr_o,
  output logic [15:0]             screen_refresh_dpytap_o,
  output logic                    screen_refresh_org_o,

  output logic [7:0]              hscroll_o,
  output logic                    hscroll_set_o,

  output logic [SLOT_W+9:0]          vram_addr_o,
  output logic [15:0]                vram_din_o,
  output logic                       vram_we_o,
  output logic                       vram_cs_o,
  input  logic [15:0]                vram_dout_i,
  input  logic                       vram_ok_i,

  input  logic [7:0]                 pal_video_addr_i,
  output logic [23:0]                pal_video_rgb_o,

  output logic [8:0]                 vrow_otab_addr_o,
  output logic                       vrow_otab_we_o,
  output logic [SLOT_W-1:0]          vrow_otab_din_o,
  input  logic [SLOT_W-1:0]          vrow_otab_q_i,
  output logic [SLOT_W-1:0]          vrow_btab_addr_o,
  output logic                       vrow_btab_we_o,
  output logic [SLOT_W-1:0]          vrow_btab_din_o,
  input  logic [SLOT_W-1:0]          vrow_btab_q_i,
  output logic [SLOT_W+3:0]          vrow_dirty_addr_o,
  output logic                       vrow_dirty_we_o,
  output logic [31:0]                vrow_dirty_din_o,
  input  logic [31:0]                vrow_dirty_q_i,
  output logic [SLOT_W-1:0]          vrow_refc_addr_o,
  output logic                       vrow_refc_we_o,
  output logic [10:0]                vrow_refc_din_o,
  input  logic [10:0]                vrow_refc_q_i,
  output logic [SLOT_W-1:0]          vrow_cnt_addr_o,
  output logic                       vrow_cnt_we_o,
  output logic [9:0]                 vrow_cnt_din_o,
  input  logic [9:0]                 vrow_cnt_q_i,
  output logic [SLOT_W-1:0]          vrow_fstk_addr_o,
  output logic                       vrow_fstk_we_o,
  output logic [SLOT_W-1:0]          vrow_fstk_din_o,
  input  logic [SLOT_W-1:0]          vrow_fstk_q_i,

  output logic                       dbg_evict_o,
  output logic                       dbg_phys_o
);

  wire in_ramdac_window = (cycle_addr_i[ADDR_WIDTH-1:8] == 24'h040000);
  wire is_index_w       = in_ramdac_window && (cycle_addr_i[7:4] == 4'h0);
  wire is_pal_rw        = in_ramdac_window && (cycle_addr_i[7:4] == 4'h1);
  wire is_index_r_w     = in_ramdac_window && (cycle_addr_i[7:4] == 4'h3);
  wire is_hscroll       = in_ramdac_window && (cycle_addr_i[7:4] == 4'h9);
  wire in_vram          = (cycle_addr_i[ADDR_WIDTH-1:22] == '0);
  wire in_prog_ram      = (cycle_addr_i[ADDR_WIDTH-2:22] == '1);

  function automatic logic is_word_kind(input local_cycle_kind_t k);
    is_word_kind = (k == LOCAL_CYCLE_WORD_READ) || (k == LOCAL_CYCLE_WORD_WRITE);
  endfunction

  function automatic logic is_pixel_kind(input local_cycle_kind_t k);
    is_pixel_kind = (k == LOCAL_CYCLE_PIXEL_MTR) || (k == LOCAL_CYCLE_PIXEL_RTM);
  endfunction

  function automatic logic is_write_kind(input local_cycle_kind_t k);
    is_write_kind = (k == LOCAL_CYCLE_WORD_WRITE) || (k == LOCAL_CYCLE_PIXEL_RTM);
  endfunction

  typedef enum logic [5:0] {
    S_IDLE, S_WAIT, S_ACK,
    S_L0, S_L1, S_L2,
    S_DSET, S_CMP,
    S_W0RD,
    S_RINC0, S_RINC1,
    S_RDEC0, S_RDEC1, S_RFREE, S_RFB,
    S_OTW,
    S_POP0, S_POP1, S_CNEW,
    S_CDCLR,
    S_CK0, S_CK1, S_CBIT,
    S_XLK, S_XCHK, S_XRD, S_XGAP, S_XWR, S_XNEXT
  } state_t;

  typedef enum logic [1:0] { X_PMTR, X_PRTM, X_COW } xmode_t;

  typedef enum logic [2:0] { RT_ACK, RT_MTR_DEC, RT_MTR_W0, RT_RTM_OTW, RT_COW_DEC, RT_COW_OTW } ret_t;

  localparam int unsigned ROW_WORDS_LOG2 = 9;
  localparam int unsigned ROW_W          = VRAM_ADDR_WIDTH - ROW_WORDS_LOG2;

  state_t                  state_q;
  local_cycle_kind_t       kind_q;
  logic [ADDR_WIDTH-1:0]   addr_q;
  local_word_t             wdata_q;
  local_word_t             io_rdata_q;
  logic [13:0]             srfaddr_q;
  logic [15:0]             dpytap_q;
  logic                    screen_org_q;
  logic                    ramdac_index_w_q, ramdac_index_r_w_q, ramdac_pal_w_q, ramdac_pal_r_q;

  logic ramdac_hit_q;
  logic [7:0] hscroll_q;
  logic       hscroll_set_q;
  assign hscroll_o     = hscroll_q;
  assign hscroll_set_o = hscroll_set_q;
  always_ff @(posedge clk) begin
    if (rst) begin
      hscroll_q     <= 8'd0;
      hscroll_set_q <= 1'b0;
    end else if (state_q == S_IDLE && cycle_req_i && cycle_kind_i == LOCAL_CYCLE_WORD_WRITE && is_hscroll) begin
      hscroll_q     <= cycle_wdata_i[7:0];
      hscroll_set_q <= 1'b1;
    end
  end
  logic vram_hit_q, prog_hit_q;

  logic screen_refresh_pulse_q;

  wire [VRAM_ADDR_WIDTH-1:0] op_waddr = addr_q[VRAM_ADDR_WIDTH+LOCAL_WORD_ADDR_LSB-1:LOCAL_WORD_ADDR_LSB];
  wire [ROW_W-1:0]           op_row   = op_waddr[VRAM_ADDR_WIDTH-1:ROW_WORDS_LOG2];
  wire [ROW_WORDS_LOG2-1:0]  op_col   = op_waddr[ROW_WORDS_LOG2-1:0];
  wire [VRAM_ADDR_WIDTH-1:0] in_waddr = cycle_addr_i[VRAM_ADDR_WIDTH+LOCAL_WORD_ADDR_LSB-1:LOCAL_WORD_ADDR_LSB];
  wire [ROW_W-1:0]           in_row   = in_waddr[VRAM_ADDR_WIDTH-1:ROW_WORDS_LOG2];

  logic                        sr_full_q;
  logic                        sr_has_q = 1'b0;
  logic [SLOT_W-1:0]           sr_slot_q = '0;
  logic [15:0]                 sr_word0_q;
  wire  [15:0]                 sr_q;

  logic [SLOT_W-1:0]           slot_q;
  logic                        need_dset_q;
  logic [31:0]                 dirty_word_q;

  logic [SLOT_W-1:0]           op_s_q, op_b_q;
  logic [9:0]                  op_cnt_q;
  logic [SLOT_W-1:0]           old_slot_q;
  logic                        old_has_q;
  logic [SLOT_W-1:0]           r_slot_q;
  ret_t                        ret_q;

  logic [SLOT_W:0]             fhead_q = '0;
  logic [SLOT_W:0]             ftail_q = (SLOT_W+1)'((1 << SLOT_W) - 512);
  logic [SLOT_W-1:0]           cow_n_q;
  logic                        cow_ident_q;
  logic [3:0]                  k_q;
  logic [31:0]                 cw_q;

  xmode_t                      x_mode_q;
  logic [ROW_WORDS_LOG2-1:0]   x_c_q;
  logic [SLOT_W-1:0]           x_src_q, x_dst_q;
  logic [15:0]                 x_data_q;

  function automatic logic [10:0] refc_init(input logic [SLOT_W-1:0] s);
    refc_init = 11'((s >> 9) == 0);
  endfunction
  function automatic logic [SLOT_W-1:0] fstk_init(input logic [SLOT_W:0] i);
    fstk_init = SLOT_W'(i + 512);
  endfunction

  wire [SLOT_W-1:0] l1_s      = vrow_otab_q_i ^ SLOT_W'(op_row);
  wire [SLOT_W-1:0] l2_b      = vrow_btab_q_i ^ op_s_q;
  wire [10:0]       l2_ref    = vrow_refc_q_i ^ refc_init(op_s_q);
  wire              l2_is_mtr = (kind_q == LOCAL_CYCLE_PIXEL_MTR);
  wire [4:0]        l_bit     = l2_is_mtr ? 5'd0 : op_col[4:0];
  wire              l2_dbit   = vrow_dirty_q_i[l_bit];
  wire [SLOT_W-1:0] l2_phys   = (l2_b == op_s_q || l2_dbit) ? op_s_q : l2_b;
  wire [10:0]       r_cnt     = vrow_refc_q_i ^ refc_init(r_slot_q);
  logic [4:0]       cw_ffs;
  always_comb begin
    cw_ffs = 5'd0;
    for (int i = 31; i >= 0; i--) if (cw_q[i]) cw_ffs = 5'(i);
  end

  always_comb begin
    vrow_otab_addr_o  = (state_q == S_IDLE) ? 9'(in_row) : 9'(op_row);
    vrow_otab_we_o    = 1'b0;
    vrow_otab_din_o   = ((kind_q == LOCAL_CYCLE_PIXEL_RTM) ? sr_slot_q : cow_n_q) ^ SLOT_W'(op_row);
    vrow_btab_addr_o  = l1_s;
    vrow_btab_we_o    = 1'b0;
    vrow_btab_din_o   = (cow_ident_q ? op_s_q : op_b_q) ^ cow_n_q;
    vrow_dirty_addr_o = {l1_s, (kind_q == LOCAL_CYCLE_PIXEL_MTR) ? 4'd0 : op_col[8:5]};
    vrow_dirty_we_o   = 1'b0;
    vrow_dirty_din_o  = '0;
    vrow_refc_addr_o  = l1_s;
    vrow_refc_we_o    = 1'b0;
    vrow_refc_din_o   = '0;
    vrow_cnt_addr_o   = l1_s;
    vrow_cnt_we_o     = 1'b0;
    vrow_cnt_din_o    = cow_ident_q ? 10'd0 : op_cnt_q;
    vrow_fstk_addr_o  = SLOT_W'(fhead_q);
    vrow_fstk_we_o    = 1'b0;
    vrow_fstk_din_o   = r_slot_q ^ fstk_init(ftail_q);
    unique case (state_q)
      S_DSET: begin
        vrow_dirty_addr_o = {op_s_q, op_col[8:5]};
        vrow_dirty_we_o   = VROW;
        vrow_dirty_din_o  = dirty_word_q | (32'd1 << op_col[4:0]);
        vrow_cnt_addr_o   = op_s_q;
        vrow_cnt_we_o     = VROW;
        vrow_cnt_din_o    = op_cnt_q + 10'd1;
      end
      S_CMP: begin
        vrow_btab_addr_o = op_s_q;
        vrow_btab_we_o   = VROW;
        vrow_btab_din_o  = '0;
      end
      S_RINC0, S_RDEC0: vrow_refc_addr_o = r_slot_q;
      S_RINC1: begin
        vrow_refc_addr_o = r_slot_q;
        vrow_refc_we_o   = VROW;
        vrow_refc_din_o  = (r_cnt + 11'd1) ^ refc_init(r_slot_q);
      end
      S_RDEC1: begin
        vrow_refc_addr_o = r_slot_q;
        vrow_refc_we_o   = VROW;
        vrow_refc_din_o  = (r_cnt - 11'd1) ^ refc_init(r_slot_q);
      end
      S_RFREE: begin
        vrow_fstk_addr_o = SLOT_W'(ftail_q);
        vrow_fstk_we_o   = VROW;
        vrow_btab_addr_o = r_slot_q;
      end
      S_OTW: vrow_otab_we_o = VROW;
      S_CNEW: begin
        vrow_btab_addr_o = cow_n_q;
        vrow_btab_we_o   = VROW;
        vrow_refc_addr_o = cow_n_q;
        vrow_refc_we_o   = VROW;
        vrow_refc_din_o  = 11'd1 ^ refc_init(cow_n_q);
        vrow_cnt_addr_o  = cow_n_q;
        vrow_cnt_we_o    = VROW;
      end
      S_CDCLR: begin
        vrow_dirty_addr_o = {cow_n_q, k_q};
        vrow_dirty_we_o   = VROW;
      end
      S_CK0: vrow_dirty_addr_o = {op_s_q, k_q};
      S_CK1: begin
        vrow_dirty_addr_o = {cow_n_q, k_q};
        vrow_dirty_we_o   = VROW;
        vrow_dirty_din_o  = vrow_dirty_q_i;
      end
      default: ;
    endcase
  end

  wire sr_buf_we = !VROW && (state_q == S_XRD) && (x_mode_q == X_PMTR) && vram_ok_i;

  jtframe_ram #(.DW(16), .AW(ROW_WORDS_LOG2)) u_shiftreg(
    .clk  ( clk         ),
    .cen  ( 1'b1        ),
    .data ( vram_dout_i ),
    .addr ( x_c_q       ),
    .we   ( sr_buf_we   ),
    .q    ( sr_q        )
  );

  wire vram_access_q   = is_word_kind(kind_q) && (vram_hit_q || prog_hit_q);
  wire write_kind_q    = is_write_kind(kind_q);
  wire screen_kind_q   = (kind_q == LOCAL_CYCLE_SCREEN_REFRESH);
  wire ready           = vram_access_q ? vram_ok_i
                        : screen_kind_q ? scanout_line_done_i
                        : 1'b1;

  always_comb begin
    vram_addr_o = prog_hit_q ? {1'b1, (SLOT_W+9)'(op_waddr)} : {1'b0, slot_q, op_col};
    vram_din_o  = wdata_q;
    vram_we_o   = 1'b0;
    vram_cs_o   = 1'b0;
    unique case (state_q)
      S_WAIT: begin
        vram_cs_o = vram_access_q;
        vram_we_o = vram_access_q && write_kind_q;
      end
      S_W0RD: begin
        vram_addr_o = {1'b0, slot_q, {ROW_WORDS_LOG2{1'b0}}};
        vram_cs_o   = 1'b1;
      end
      S_XRD: begin
        vram_addr_o = {1'b0, x_src_q, x_c_q};
        vram_cs_o   = 1'b1;
      end
      S_XWR: begin
        vram_addr_o = {1'b0, x_dst_q, x_c_q};
        vram_din_o  = x_data_q;
        vram_cs_o   = 1'b1;
        vram_we_o   = 1'b1;
      end
      default: ;
    endcase
  end

  logic [7:0]  ramdac_rdata;
  logic [7:0]  ramdac_rdata_q;
  logic [15:0] vram_rdata_q;

  assign cycle_ack_o   = (state_q == S_ACK);

  assign cycle_rdata_o = (kind_q == LOCAL_CYCLE_IO_READ) ? io_rdata_q
                       : ramdac_hit_q ? {8'h00, ramdac_rdata_q}
                       : (kind_q == LOCAL_CYCLE_PIXEL_MTR) ? sr_word0_q
                       : ((kind_q == LOCAL_CYCLE_WORD_READ) && (vram_hit_q || prog_hit_q))
                       ? vram_rdata_q : '0;

  assign screen_refresh_pulse_o   = screen_refresh_pulse_q;
  assign screen_refresh_srfaddr_o = srfaddr_q;
  assign screen_refresh_dpytap_o  = dpytap_q;
  assign screen_refresh_org_o     = screen_org_q;

  megaphx_ramdac u_ramdac (
    .clk(clk), .rst(rst),
    .sel_index_w_i  (ramdac_index_w_q),
    .sel_index_r_w_i(ramdac_index_r_w_q),
    .sel_pal_w_i    (ramdac_pal_w_q),
    .sel_pal_r_i    (ramdac_pal_r_q),
    .wdata_i        (wdata_q[7:0]),
    .rdata_o        (ramdac_rdata),
    .video_addr_i   (pal_video_addr_i),
    .video_rgb_o    (pal_video_rgb_o)
  );

  logic [18:0] rb_key_q [2];
  logic [15:0] rb_dat_q [2];
  logic [1:0]  rb_v_q;
  logic        rb_lru_q;
  wire  [18:0] rb_key_in = {in_prog_ram, cycle_addr_i[21:4]};
  wire         rb_mem_in = in_vram || in_prog_ram;
  wire  [1:0]  rb_match  = {rb_v_q[1] && rb_key_q[1] == rb_key_in, rb_v_q[0] && rb_key_q[0] == rb_key_in};
  wire         rb_hit    = RBUF && cycle_req_i && (cycle_kind_i == LOCAL_CYCLE_WORD_READ) && rb_mem_in
                           && (rb_match != 2'b00);
  wire  [15:0] rb_hit_dat = rb_match[1] ? rb_dat_q[1] : rb_dat_q[0];

  always_ff @(posedge clk) begin
    if (rst || !RBUF) begin
      rb_v_q   <= 2'b00;
      rb_lru_q <= 1'b0;
    end else if (state_q == S_IDLE && cycle_req_i) begin
      if (is_pixel_kind(cycle_kind_i)) rb_v_q <= 2'b00;
      else if (cycle_kind_i == LOCAL_CYCLE_WORD_WRITE && rb_mem_in) begin
        for (int i = 0; i < 2; i++) if (rb_match[i]) rb_dat_q[i] <= cycle_wdata_i;
      end else if (rb_hit) rb_lru_q <= rb_match[0];
    end else if (state_q == S_WAIT && ready && kind_q == LOCAL_CYCLE_WORD_READ && vram_access_q) begin
      rb_key_q[rb_lru_q] <= {prog_hit_q, addr_q[21:4]};
      rb_dat_q[rb_lru_q] <= vram_dout_i;
      rb_v_q[rb_lru_q]   <= 1'b1;
      rb_lru_q           <= !rb_lru_q;
    end
  end

  always_ff @(posedge clk) begin
    ramdac_index_w_q   <= 1'b0;
    ramdac_index_r_w_q <= 1'b0;
    ramdac_pal_w_q     <= 1'b0;
    ramdac_pal_r_q     <= 1'b0;
    screen_refresh_pulse_q <= 1'b0;

    if (rst) begin
      state_q           <= S_IDLE;
      kind_q            <= LOCAL_CYCLE_WORD_READ;
      addr_q            <= '0;
      wdata_q           <= '0;
      io_rdata_q        <= '0;
      sr_full_q         <= 1'b0;
      sr_word0_q        <= '0;
      srfaddr_q         <= '0;
      dpytap_q          <= '0;
      screen_org_q      <= 1'b0;
      ramdac_hit_q      <= 1'b0;
      vram_hit_q        <= 1'b0;
      prog_hit_q        <= 1'b0;
      ramdac_rdata_q    <= '0;
      vram_rdata_q      <= '0;
      slot_q            <= '0;
      need_dset_q       <= 1'b0;
      x_c_q             <= '0;
    end else begin
      unique case (state_q)
        S_IDLE: begin
          if (cycle_req_i) begin
            kind_q            <= cycle_kind_i;
            addr_q            <= cycle_addr_i;
            wdata_q           <= cycle_wdata_i;
            io_rdata_q        <= cycle_io_rdata_i;
            srfaddr_q         <= cycle_srfaddr_i;
            dpytap_q          <= cycle_dpytap_i;
            screen_org_q      <= cycle_screen_org_i;
            ramdac_hit_q      <= is_word_kind(cycle_kind_i)
                               && (is_index_w || is_pal_rw || is_index_r_w);

            vram_hit_q        <= is_pixel_kind(cycle_kind_i) ? 1'b1
                               : (is_word_kind(cycle_kind_i) && in_vram);
            prog_hit_q        <= is_word_kind(cycle_kind_i) && in_prog_ram;
            screen_refresh_pulse_q <= (cycle_kind_i == LOCAL_CYCLE_SCREEN_REFRESH);
            need_dset_q       <= 1'b0;
            slot_q            <= SLOT_W'(in_row);
            state_q           <= S_WAIT;

            if (VROW) begin
              if ((is_word_kind(cycle_kind_i) && in_vram) ||
                  (is_pixel_kind(cycle_kind_i) && in_vram &&
                   !(cycle_kind_i == LOCAL_CYCLE_PIXEL_MTR && sr_full_q)))
                state_q <= S_L1;
            end else if (is_pixel_kind(cycle_kind_i) && in_vram) begin
              if (cycle_kind_i == LOCAL_CYCLE_PIXEL_RTM) begin
                sr_full_q <= 1'b0;
                x_mode_q  <= X_PRTM;
                x_dst_q   <= SLOT_W'(in_row);
                x_c_q     <= '0;
                state_q   <= S_XLK;
              end else if (!sr_full_q) begin
                sr_full_q <= 1'b1;
                x_mode_q  <= X_PMTR;
                x_src_q   <= SLOT_W'(in_row);
                x_c_q     <= '0;
                state_q   <= S_XRD;
              end
            end

            if (is_word_kind(cycle_kind_i)) begin
              if (cycle_kind_i == LOCAL_CYCLE_WORD_WRITE) begin
                ramdac_index_w_q   <= is_index_w;
                ramdac_index_r_w_q <= is_index_r_w;
                ramdac_pal_w_q     <= is_pal_rw;
              end else begin
                ramdac_pal_r_q     <= is_pal_rw;
              end
            end
            if (rb_hit) begin
              vram_rdata_q <= rb_hit_dat;
              state_q      <= S_ACK;
            end
          end
        end

        S_L0: state_q <= S_L1;
        S_L1: begin
          op_s_q  <= l1_s;
          state_q <= S_L2;
        end
        S_L2: begin
          op_b_q       <= l2_b;
          op_cnt_q     <= vrow_cnt_q_i;
          dirty_word_q <= vrow_dirty_q_i;
          unique case (kind_q)
            LOCAL_CYCLE_WORD_READ: begin
              slot_q  <= l2_phys;
              state_q <= S_WAIT;
            end
            LOCAL_CYCLE_WORD_WRITE: begin
              if (l2_ref == 11'd1) begin
                slot_q      <= op_s_q;
                need_dset_q <= (l2_b != op_s_q) && !l2_dbit;
                state_q     <= S_WAIT;
              end else begin
                cow_ident_q <= (l2_b == op_s_q);
                state_q     <= S_POP0;
              end
            end
            LOCAL_CYCLE_PIXEL_MTR: begin
              sr_full_q  <= 1'b1;
              slot_q     <= l2_phys;
              old_has_q  <= sr_has_q;
              old_slot_q <= sr_slot_q;
              if (sr_has_q && sr_slot_q == op_s_q) state_q <= S_W0RD;
              else begin
                sr_has_q  <= 1'b1;
                sr_slot_q <= op_s_q;
                r_slot_q  <= op_s_q;
                ret_q     <= RT_MTR_DEC;
                state_q   <= S_RINC0;
              end
            end
            default: begin
              sr_full_q  <= 1'b0;
              old_slot_q <= op_s_q;
              if (!sr_has_q || sr_slot_q == op_s_q) state_q <= S_ACK;
              else begin
                r_slot_q <= sr_slot_q;
                ret_q    <= RT_RTM_OTW;
                state_q  <= S_RINC0;
              end
            end
          endcase
        end

        S_DSET: state_q <= (op_cnt_q == 10'd511) ? S_CMP : S_ACK;
        S_CMP: begin
          r_slot_q <= op_b_q;
          ret_q    <= RT_ACK;
          state_q  <= S_RDEC0;
        end

        S_W0RD: if (vram_ok_i) begin
          sr_word0_q <= vram_dout_i;
          state_q    <= S_ACK;
        end

        S_RINC0: state_q <= S_RINC1;
        S_RDEC0: state_q <= S_RDEC1;
        S_RINC1, S_RDEC1, S_RFB: begin
          if (state_q == S_RDEC1 && r_cnt == 11'd1) state_q <= S_RFREE;
          else if (state_q == S_RFB && ((vrow_btab_q_i ^ r_slot_q) != r_slot_q)) begin
            r_slot_q <= vrow_btab_q_i ^ r_slot_q;
            state_q  <= S_RDEC0;
          end else begin
            unique case (ret_q)
              RT_MTR_DEC: begin
                if (old_has_q) begin
                  r_slot_q <= old_slot_q;
                  ret_q    <= RT_MTR_W0;
                  state_q  <= S_RDEC0;
                end else state_q <= S_W0RD;
              end
              RT_MTR_W0:  state_q <= S_W0RD;
              RT_RTM_OTW: state_q <= S_OTW;
              RT_COW_DEC: begin
                r_slot_q <= op_s_q;
                ret_q    <= RT_COW_OTW;
                state_q  <= S_RDEC0;
              end
              RT_COW_OTW: state_q <= S_OTW;
              default:    state_q <= S_ACK;
            endcase
          end
        end
        S_RFREE: begin
          ftail_q <= ftail_q + 1'b1;
          state_q <= S_RFB;
        end

        S_OTW: begin
          if (kind_q == LOCAL_CYCLE_PIXEL_RTM) begin
            r_slot_q <= old_slot_q;
            ret_q    <= RT_ACK;
            state_q  <= S_RDEC0;
          end else state_q <= S_L0;
        end

        S_POP0: begin
          fhead_q <= fhead_q + 1'b1;
          state_q <= S_POP1;
        end
        S_POP1: begin
          cow_n_q <= vrow_fstk_q_i ^ fstk_init(fhead_q - 1'b1);
          state_q <= S_CNEW;
        end
        S_CNEW: begin
          k_q     <= '0;
          state_q <= cow_ident_q ? S_CDCLR : S_CK0;
        end
        S_CDCLR: begin
          k_q <= k_q + 1'b1;
          if (k_q == 4'hf) state_q <= S_OTW;
        end
        S_CK0: state_q <= S_CK1;
        S_CK1: begin
          cw_q    <= vrow_dirty_q_i;
          state_q <= S_CBIT;
        end
        S_CBIT: begin
          if (cw_q != '0) begin
            x_mode_q <= X_COW;
            x_src_q  <= op_s_q;
            x_dst_q  <= cow_n_q;
            x_c_q    <= {k_q, cw_ffs};
            cw_q     <= cw_q & ~(32'd1 << cw_ffs);
            state_q  <= S_XRD;
          end else if (k_q != 4'hf) begin
            k_q     <= k_q + 1'b1;
            state_q <= S_CK0;
          end else begin
            r_slot_q <= op_b_q;
            ret_q    <= RT_COW_DEC;
            state_q  <= S_RINC0;
          end
        end

        S_XLK: state_q <= S_XCHK;
        S_XCHK: begin
          x_data_q <= sr_q;
          state_q  <= S_XWR;
        end
        S_XRD: if (vram_ok_i) begin
          x_data_q <= vram_dout_i;
          if (x_c_q == '0 && x_mode_q == X_PMTR) sr_word0_q <= vram_dout_i;
          state_q  <= (x_mode_q == X_PMTR) ? S_XNEXT : S_XGAP;
        end
        S_XGAP: state_q <= S_XWR;
        S_XWR:  if (vram_ok_i) state_q <= (x_mode_q == X_COW) ? S_CBIT : S_XNEXT;
        S_XNEXT: begin
          if (x_c_q != '1) begin
            x_c_q   <= x_c_q + 1'b1;
            state_q <= (x_mode_q == X_PMTR) ? S_XRD : S_XLK;
          end else state_q <= S_ACK;
        end

        S_WAIT: begin

          if (ramdac_hit_q) ramdac_rdata_q <= ramdac_rdata;
          if (ready) begin
            vram_rdata_q <= vram_dout_i;
            state_q      <= need_dset_q ? S_DSET : S_ACK;
          end
        end

        S_ACK:  if (!cycle_req_i) state_q <= S_IDLE;
        default: state_q <= S_IDLE;
      endcase
    end
  end

`ifndef SYNTHESIS
  always @(posedge clk) if (VROW && state_q == S_POP0 && fhead_q == ftail_q)
    $display("ERROR megaphx_tms_vram_adapter: cola de huecos libres vacia (t=%0t)", $time);
`endif

  logic dbg_evict_q = 1'b0;
  always_ff @(posedge clk) begin
    if (state_q == S_POP0) dbg_evict_q <= 1'b1;
    else if (state_q == S_L0) dbg_evict_q <= 1'b0;
  end
  assign dbg_evict_o = dbg_evict_q;
  assign dbg_phys_o  = (state_q == S_XLK || state_q == S_XCHK || state_q == S_XRD || state_q == S_XGAP ||
                        state_q == S_XWR || state_q == S_XNEXT);

endmodule : megaphx_tms_vram_adapter

`default_nettype wire
