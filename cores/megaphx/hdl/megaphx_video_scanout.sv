`default_nettype none

module megaphx_video_scanout #(
  parameter int unsigned VRAM_ADDR_WIDTH = 18,
  parameter int unsigned WIDTH_WORDS     = 81,
  parameter int unsigned WIDTH_WORDS8    = 169,
  parameter int unsigned EDGE_X          = 320,

  parameter bit          VROW            = 1'b0,
  parameter int unsigned SLOT_W          = VROW ? 11 : VRAM_ADDR_WIDTH - 9
)(
  input  logic        clk,
  input  logic        rst,

  input  logic        bpp8_i,
  input  logic [7:0]  hscroll_i,
  input  logic        hscroll_set_i,
  input  logic        edge_mask_i,

  input  logic        screen_refresh_pulse_i,
  input  logic [13:0] screen_refresh_srfaddr_i,
  input  logic [15:0] screen_refresh_dpytap_i,
  input  logic        screen_refresh_org_i,

  output logic [SLOT_W+8:0]          vram_addr_o,
  output logic                       vram_cs_o,
  input  logic [15:0]                vram_dout_i,
  input  logic                       vram_ok_i,

  output logic [7:0]  pal_addr_o,
  input  logic [23:0] pal_rgb_i,

  output logic         pixel_valid_o,
  output logic [23:0]  pixel_rgb_o,
  output logic         line_done_o,

  output logic [8:0]                 vrow_otab_addr_o,
  input  logic [SLOT_W-1:0]          vrow_otab_q_i,
  output logic [SLOT_W-1:0]          vrow_btab_addr_o,
  input  logic [SLOT_W-1:0]          vrow_btab_q_i,
  output logic [SLOT_W+3:0]          vrow_dirty_addr_o,
  input  logic [31:0]                vrow_dirty_q_i
);

  localparam int unsigned WMAX = (WIDTH_WORDS8 > WIDTH_WORDS) ? WIDTH_WORDS8 : WIDTH_WORDS;
  localparam int unsigned WORD_COUNT_WIDTH = $clog2(WMAX + 2);
  localparam int unsigned PMAX = (WIDTH_WORDS8 * 2 > WIDTH_WORDS * 4) ? WIDTH_WORDS8 * 2 : WIDTH_WORDS * 4;
  localparam int unsigned PIX_W = $clog2(PMAX + 1);

  typedef enum logic [2:0] { S_IDLE, S_LO1, S_LO2, S_LO3, S_LK1, S_LK2, S_FETCH, S_DRAIN } state_t;

  state_t                        state_q;
  logic [13:0]                   dpyadr14;
  logic [11:0]                   rowaddr_q;
  logic [7:0]                    coladdr_q;
  logic [WORD_COUNT_WIDTH-1:0]   fetch_cnt_q;
  logic [WORD_COUNT_WIDTH-1:0]   unp_cnt_q;
  logic [WORD_COUNT_WIDTH-1:0]   last_word;
  logic [15:0]                   buf_q;
  logic                          buf_v_q;
  logic [15:0]                   word_q;
  logic                          unp_q;
  logic [1:0]                    sub_q;
  logic                          bpp8_q;
  logic [1:0]                    off_q;
  logic                          first_q;
  logic                          edge_q;
  logic [PIX_W-1:0]              pix_cnt_q;
  logic [PIX_W-1:0]              last_pix;

  assign last_word = (bpp8_q ? WORD_COUNT_WIDTH'(WIDTH_WORDS8 - 1) : WORD_COUNT_WIDTH'(WIDTH_WORDS - 1))
                   + WORD_COUNT_WIDTH'(off_q != 2'd0);
  assign last_pix  = bpp8_q ? PIX_W'(WIDTH_WORDS8 * 2 - 1) : PIX_W'(WIDTH_WORDS * 4 - 1);

  wire [7:0] hs_m2 = hscroll_i - 8'd2;
  wire [7:0] hs_m1 = hscroll_i - 8'd1;
  wire [1:0] off_new = !hscroll_set_i ? 2'd0 : (bpp8_i ? {1'b0, hs_m1[0]} : hs_m2[1:0]);

  assign dpyadr14 = screen_refresh_org_i ? screen_refresh_srfaddr_i : ~screen_refresh_srfaddr_i;

  wire [VRAM_ADDR_WIDTH-1:0] row_base_word = (VRAM_ADDR_WIDTH)'({rowaddr_q, 8'h00});

  wire [VRAM_ADDR_WIDTH-1:0]  log_word = row_base_word | (VRAM_ADDR_WIDTH)'(coladdr_q);
  wire [VRAM_ADDR_WIDTH-10:0] log_row  = log_word[VRAM_ADDR_WIDTH-1:9];
  wire [8:0]                  log_col  = log_word[8:0];
  logic [SLOT_W-1:0]          s_q, b_q, phys_q;
  wire  [SLOT_W-1:0]          lo2_s    = vrow_otab_q_i ^ SLOT_W'(log_row);

  assign vrow_otab_addr_o  = 9'(log_row);
  assign vrow_btab_addr_o  = lo2_s;
  assign vrow_dirty_addr_o = {s_q, log_col[8:5]};

  assign vram_addr_o = VROW ? {phys_q, log_col} : (SLOT_W+9)'(log_word);
  assign vram_cs_o   = (state_q == S_FETCH);

  wire [3:0] nibble = word_q[sub_q*4 +: 4];
  wire [7:0] byte_v = word_q[sub_q[0]*8 +: 8];

  assign pal_addr_o    = bpp8_q ? byte_v : {4'h0, nibble};

  wire  edge_cut = edge_q && (pix_cnt_q > PIX_W'(EDGE_X - 2));
  logic edge_cut_q;
  always_ff @(posedge clk) edge_cut_q <= edge_cut;
  assign pixel_rgb_o   = edge_cut_q ? 24'h000000 : pal_rgb_i;
  assign pixel_valid_o = unp_q;

  wire unp_last_sub = bpp8_q ? sub_q[0] : (sub_q == 2'd3);
  wire unp_free     = !unp_q || unp_last_sub;
  wire unp_line_end = unp_q && (pix_cnt_q == last_pix);
  wire take_buf     = buf_v_q && unp_free && !unp_line_end;
  wire fetch_acc    = (state_q == S_FETCH) && vram_ok_i && (!buf_v_q || take_buf);

  logic line_done_q;
  assign line_done_o = line_done_q;

  always_ff @(posedge clk) begin
    line_done_q <= 1'b0;

    if (rst) begin
      state_q     <= S_IDLE;
      rowaddr_q   <= '0;
      coladdr_q   <= '0;
      fetch_cnt_q <= '0;
      unp_cnt_q   <= '0;
      buf_q       <= '0;
      buf_v_q     <= 1'b0;
      word_q      <= '0;
      unp_q       <= 1'b0;
      sub_q       <= '0;
      bpp8_q      <= 1'b0;
      edge_q      <= 1'b0;
    end else begin

      unique case (state_q)
        S_IDLE: begin
          if (screen_refresh_pulse_i) begin
            bpp8_q      <= bpp8_i;
            off_q       <= off_new;
            edge_q      <= edge_mask_i && !bpp8_i;
            first_q     <= 1'b1;
            pix_cnt_q   <= '0;
            rowaddr_q   <= dpyadr14[13:2];

            coladdr_q   <= ({dpyadr14[1:0], 6'h00} | screen_refresh_dpytap_i[7:0]);
            fetch_cnt_q <= '0;
            unp_cnt_q   <= '0;
            state_q     <= VROW ? S_LO1 : S_FETCH;
          end
        end
        S_LO1: state_q <= S_LO2;
        S_LO2: begin
          s_q     <= lo2_s;
          phys_q  <= lo2_s;
          state_q <= S_LO3;
        end
        S_LO3: begin
          b_q     <= vrow_btab_q_i ^ s_q;
          state_q <= ((vrow_btab_q_i ^ s_q) == s_q) ? S_FETCH : S_LK1;
        end
        S_LK1: state_q <= S_LK2;
        S_LK2: begin
          phys_q  <= vrow_dirty_q_i[log_col[4:0]] ? s_q : b_q;
          state_q <= S_FETCH;
        end
        S_FETCH: begin
          if (fetch_acc) begin
            fetch_cnt_q <= fetch_cnt_q + 1'b1;
            coladdr_q   <= coladdr_q + 1'b1;
            if (fetch_cnt_q == last_word) state_q <= S_DRAIN;
            else                          state_q <= (VROW && b_q != s_q) ? S_LK1 : S_FETCH;
          end
        end
        S_DRAIN: if (unp_line_end) state_q <= S_IDLE;
        default: state_q <= S_IDLE;
      endcase

      if (fetch_acc) begin
        buf_q   <= vram_dout_i;
        buf_v_q <= 1'b1;
      end else if (take_buf) begin
        buf_v_q <= 1'b0;
      end

      if (unp_q) begin
        sub_q     <= sub_q + 1'b1;
        pix_cnt_q <= pix_cnt_q + 1'b1;
      end
      if (unp_q && unp_last_sub) begin
        unp_cnt_q <= unp_cnt_q + 1'b1;
        unp_q     <= 1'b0;
      end
      if (unp_line_end) begin

        line_done_q <= 1'b1;
        unp_q       <= 1'b0;
        buf_v_q     <= 1'b0;
      end
      if (take_buf) begin
        word_q  <= buf_q;
        sub_q   <= first_q ? off_q : 2'd0;
        first_q <= 1'b0;
        unp_q   <= 1'b1;
      end
    end
  end

endmodule : megaphx_video_scanout

`default_nettype wire
