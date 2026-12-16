`default_nettype none

module megaphx_video_top
  import tms34010_pkg::*;
#(
  parameter int unsigned VRAM_ADDR_WIDTH = 18,

  parameter int unsigned WIDTH_WORDS     = 81,
  parameter int unsigned WIDTH_WORDS8    = 169,
  parameter int unsigned WIDTH_PIXELS    = 338,

  parameter bit          DIRECT_SCREEN   = 1'b0,

  parameter bit          VROW            = 1'b0,
  parameter int unsigned SLOT_W          = VROW ? 11 : VRAM_ADDR_WIDTH - 9,

  parameter bit          PROG_CACHE      = 1'b0,

  parameter bit          LINE_ALIGN      = 1'b0,

  parameter int unsigned CRT_HSHIFT      = 26,
  parameter int unsigned CRT_VSHIFT      = 4
)(

  input  logic                    clk,
  input  logic                    rst,
  input  logic                    bpp8_i,
  input  logic                    edge_mask_i,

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

  output logic [SLOT_W+9:0]          vram_addr_o,
  output logic [15:0]                vram_din_o,
  output logic                       vram_we_o,
  output logic                       vram_cs_o,
  input  logic [15:0]                vram_dout_i,
  input  logic                       vram_ok_i,

  output logic [SLOT_W+8:0]          vram_scan_addr_o,
  output logic                       vram_scan_cs_o,
  input  logic [15:0]                vram_scan_dout_i,
  input  logic                       vram_scan_ok_i,

  input  logic                    vclk_i,
  input  logic                    vclk_rst_i,
  input  logic                    hsync_i,
  input  logic                    vsync_i,
  input  logic                    hblank_i,
  input  logic                    vblank_i,

  input  logic                    screen_direct_pulse_i,
  input  logic [13:0]             screen_direct_srfaddr_i,
  input  logic [15:0]             screen_direct_dpytap_i,
  input  logic                    screen_direct_org_i,

  input  logic                    vclk2x_i,
  input  logic                    vclk2x_rst_i,
  input  logic                    crt15k_i,

  output logic                    hsync_o,
  output logic                    vsync_o,
  output logic                    hblank_o,
  output logic                    vblank_o,
  output logic [23:0]             pixel_rgb_o,
  output logic                    dbg_evict_o,
  output logic                    dbg_phys_o
);

  logic        screen_refresh_pulse;
  logic [13:0] screen_refresh_srfaddr;
  logic [15:0] screen_refresh_dpytap;
  logic [7:0]  hscroll;
  logic        hscroll_set;
  logic        screen_refresh_org;
  logic        scanout_line_done;

  logic [7:0]  pal_video_addr;
  logic [23:0] pal_video_rgb;

  logic        scan_pixel_valid;
  logic [23:0] scan_pixel_rgb;

  logic [8:0]          vr_a_otab_addr, vr_b_otab_addr;
  logic [SLOT_W-1:0]   vr_a_otab_din, vr_a_otab_q, vr_b_otab_q;
  logic [SLOT_W-1:0]   vr_a_btab_addr, vr_a_btab_din, vr_a_btab_q, vr_b_btab_addr, vr_b_btab_q;
  logic [SLOT_W+3:0]   vr_a_dirty_addr, vr_b_dirty_addr;
  logic [31:0]         vr_a_dirty_din, vr_a_dirty_q, vr_b_dirty_q;
  logic [SLOT_W-1:0]   vr_a_refc_addr, vr_a_cnt_addr, vr_a_fstk_addr, vr_a_fstk_din, vr_a_fstk_q;
  logic [10:0]         vr_a_refc_din, vr_a_refc_q;
  logic [9:0]          vr_a_cnt_din, vr_a_cnt_q;
  logic                vr_a_otab_we, vr_a_btab_we, vr_a_dirty_we, vr_a_refc_we, vr_a_cnt_we, vr_a_fstk_we;

  logic [SLOT_W+9:0]        ad_vram_addr;
  logic [15:0]              ad_vram_din, ad_vram_dout;
  logic                     ad_vram_we, ad_vram_cs, ad_vram_ok;

  generate if (PROG_CACHE) begin : g_prog_cache

    megaphx_prog_cache #(.IDLE_FLUSH(0), .AW(SLOT_W+10)) u_prog_cache (
      .clk(clk), .rst(rst),
      .up_addr(ad_vram_addr), .up_din(ad_vram_din), .up_we(ad_vram_we), .up_cs(ad_vram_cs),
      .up_dout(ad_vram_dout), .up_ok(ad_vram_ok),
      .dn_addr(vram_addr_o), .dn_din(vram_din_o), .dn_we(vram_we_o), .dn_cs(vram_cs_o),
      .dn_dout(vram_dout_i), .dn_ok(vram_ok_i)
    );
  end else begin : g_no_prog_cache
    assign vram_addr_o  = ad_vram_addr;
    assign vram_din_o   = ad_vram_din;
    assign vram_we_o    = ad_vram_we;
    assign vram_cs_o    = ad_vram_cs;
    assign ad_vram_dout = vram_dout_i;
    assign ad_vram_ok   = vram_ok_i;
  end endgenerate

  generate if (VROW) begin : g_vrow_map
    megaphx_vrow_map #(.SLOT_W(SLOT_W)) u_vrow_map (
      .clk(clk),
      .a_otab_addr(vr_a_otab_addr), .a_otab_we(vr_a_otab_we), .a_otab_din(vr_a_otab_din), .a_otab_q(vr_a_otab_q),
      .a_btab_addr(vr_a_btab_addr), .a_btab_we(vr_a_btab_we), .a_btab_din(vr_a_btab_din), .a_btab_q(vr_a_btab_q),
      .a_dirty_addr(vr_a_dirty_addr), .a_dirty_we(vr_a_dirty_we), .a_dirty_din(vr_a_dirty_din), .a_dirty_q(vr_a_dirty_q),
      .a_refc_addr(vr_a_refc_addr), .a_refc_we(vr_a_refc_we), .a_refc_din(vr_a_refc_din), .a_refc_q(vr_a_refc_q),
      .a_cnt_addr(vr_a_cnt_addr), .a_cnt_we(vr_a_cnt_we), .a_cnt_din(vr_a_cnt_din), .a_cnt_q(vr_a_cnt_q),
      .a_fstk_addr(vr_a_fstk_addr), .a_fstk_we(vr_a_fstk_we), .a_fstk_din(vr_a_fstk_din), .a_fstk_q(vr_a_fstk_q),
      .b_otab_addr(vr_b_otab_addr), .b_otab_q(vr_b_otab_q),
      .b_btab_addr(vr_b_btab_addr), .b_btab_q(vr_b_btab_q),
      .b_dirty_addr(vr_b_dirty_addr), .b_dirty_q(vr_b_dirty_q)
    );
  end else begin : g_no_vrow_map
    assign vr_a_otab_q = '0;  assign vr_a_btab_q = '0;  assign vr_a_dirty_q = '0;
    assign vr_a_refc_q = '0;  assign vr_a_cnt_q  = '0;  assign vr_a_fstk_q  = '0;
    assign vr_b_otab_q = '0;  assign vr_b_btab_q = '0;  assign vr_b_dirty_q = '0;
  end endgenerate

  megaphx_tms_vram_adapter #(
    .VRAM_ADDR_WIDTH(VRAM_ADDR_WIDTH),
    .VROW(VROW), .SLOT_W(SLOT_W)
  ) u_adapter (
    .clk(clk), .rst(rst),
    .cycle_req_i(cycle_req_i), .cycle_kind_i(cycle_kind_i), .cycle_addr_i(cycle_addr_i),
    .cycle_wdata_i(cycle_wdata_i), .cycle_io_rdata_i(cycle_io_rdata_i), .cycle_srfaddr_i(cycle_srfaddr_i),
    .cycle_dpytap_i(cycle_dpytap_i), .cycle_screen_org_i(cycle_screen_org_i),
    .cycle_rdata_o(cycle_rdata_o), .cycle_ack_o(cycle_ack_o),
    .scanout_line_done_i(scanout_line_done),
    .screen_refresh_pulse_o(screen_refresh_pulse),
    .screen_refresh_srfaddr_o(screen_refresh_srfaddr),
    .screen_refresh_dpytap_o(screen_refresh_dpytap),
    .screen_refresh_org_o(screen_refresh_org),
    .hscroll_o(hscroll), .hscroll_set_o(hscroll_set),
    .vram_addr_o(ad_vram_addr), .vram_din_o(ad_vram_din), .vram_we_o(ad_vram_we),
    .vram_cs_o(ad_vram_cs), .vram_dout_i(ad_vram_dout), .vram_ok_i(ad_vram_ok),
    .pal_video_addr_i(pal_video_addr), .pal_video_rgb_o(pal_video_rgb),
    .vrow_otab_addr_o(vr_a_otab_addr), .vrow_otab_we_o(vr_a_otab_we), .vrow_otab_din_o(vr_a_otab_din), .vrow_otab_q_i(vr_a_otab_q),
    .vrow_btab_addr_o(vr_a_btab_addr), .vrow_btab_we_o(vr_a_btab_we), .vrow_btab_din_o(vr_a_btab_din), .vrow_btab_q_i(vr_a_btab_q),
    .vrow_dirty_addr_o(vr_a_dirty_addr), .vrow_dirty_we_o(vr_a_dirty_we), .vrow_dirty_din_o(vr_a_dirty_din), .vrow_dirty_q_i(vr_a_dirty_q),
    .vrow_refc_addr_o(vr_a_refc_addr), .vrow_refc_we_o(vr_a_refc_we), .vrow_refc_din_o(vr_a_refc_din), .vrow_refc_q_i(vr_a_refc_q),
    .vrow_cnt_addr_o(vr_a_cnt_addr), .vrow_cnt_we_o(vr_a_cnt_we), .vrow_cnt_din_o(vr_a_cnt_din), .vrow_cnt_q_i(vr_a_cnt_q),
    .vrow_fstk_addr_o(vr_a_fstk_addr), .vrow_fstk_we_o(vr_a_fstk_we), .vrow_fstk_din_o(vr_a_fstk_din), .vrow_fstk_q_i(vr_a_fstk_q),
    .dbg_evict_o(dbg_evict_o), .dbg_phys_o(dbg_phys_o)
  );

  megaphx_video_scanout #(
    .VRAM_ADDR_WIDTH(VRAM_ADDR_WIDTH),
    .WIDTH_WORDS(WIDTH_WORDS),
    .WIDTH_WORDS8(WIDTH_WORDS8),
    .VROW(VROW), .SLOT_W(SLOT_W)
  ) u_scanout (
    .clk(clk), .rst(rst), .bpp8_i(bpp8_i),

    .hscroll_i(hscroll), .hscroll_set_i(hscroll_set), .edge_mask_i(edge_mask_i),
    .screen_refresh_pulse_i  (DIRECT_SCREEN ? screen_direct_pulse_i   : screen_refresh_pulse),
    .screen_refresh_srfaddr_i(DIRECT_SCREEN ? screen_direct_srfaddr_i : screen_refresh_srfaddr),
    .screen_refresh_dpytap_i (DIRECT_SCREEN ? screen_direct_dpytap_i  : screen_refresh_dpytap),
    .screen_refresh_org_i    (DIRECT_SCREEN ? screen_direct_org_i     : screen_refresh_org),
    .vram_addr_o(vram_scan_addr_o), .vram_cs_o(vram_scan_cs_o),
    .vram_dout_i(vram_scan_dout_i), .vram_ok_i(vram_scan_ok_i),
    .pal_addr_o(pal_video_addr), .pal_rgb_i(pal_video_rgb),
    .pixel_valid_o(scan_pixel_valid), .pixel_rgb_o(scan_pixel_rgb),
    .line_done_o(scanout_line_done),
    .vrow_otab_addr_o(vr_b_otab_addr), .vrow_otab_q_i(vr_b_otab_q),
    .vrow_btab_addr_o(vr_b_btab_addr), .vrow_btab_q_i(vr_b_btab_q),
    .vrow_dirty_addr_o(vr_b_dirty_addr), .vrow_dirty_q_i(vr_b_dirty_q)
  );

  logic [23:0] rd_data;

  logic scan_pixel_valid_q, scanout_line_done_q;
  always_ff @(posedge clk) begin
    if (rst) begin
      scan_pixel_valid_q  <= 1'b0;
      scanout_line_done_q <= 1'b0;
    end else begin
      scan_pixel_valid_q  <= scan_pixel_valid;
      scanout_line_done_q <= scanout_line_done;
    end
  end

  logic hsync_2x_q1, hsync_2x_q2, vsync_2x_q1, vsync_2x_q2;
  logic hblank_2x_q1, hblank_2x_q2, vblank_2x_q1, vblank_2x_q2;
  always_ff @(posedge vclk2x_i) begin
    if (vclk2x_rst_i) begin
      hsync_2x_q1  <= 1'b0; hsync_2x_q2  <= 1'b0;
      vsync_2x_q1  <= 1'b0; vsync_2x_q2  <= 1'b0;
      hblank_2x_q1 <= 1'b0; hblank_2x_q2 <= 1'b0;
      vblank_2x_q1 <= 1'b0; vblank_2x_q2 <= 1'b0;
    end else begin
      hsync_2x_q1  <= hsync_i;   hsync_2x_q2  <= hsync_2x_q1;
      vsync_2x_q1  <= vsync_i;   vsync_2x_q2  <= vsync_2x_q1;
      hblank_2x_q1 <= hblank_i;  hblank_2x_q2 <= hblank_2x_q1;
      vblank_2x_q1 <= vblank_i;  vblank_2x_q2 <= vblank_2x_q1;
    end
  end

  logic       hb_2x_prev_q;
  logic       vb_line_d_q, vs_line_d_q;
  wire        line_start_2x = hblank_2x_q2 && !hb_2x_prev_q;
  always_ff @(posedge vclk2x_i) begin
    if (vclk2x_rst_i) begin
      hb_2x_prev_q <= 1'b0;
      vb_line_d_q  <= 1'b1;
      vs_line_d_q  <= 1'b0;
    end else begin
      hb_2x_prev_q <= hblank_2x_q2;
      if (line_start_2x) begin
        vb_line_d_q <= vblank_2x_q2;
        vs_line_d_q <= vsync_2x_q2;
      end
    end
  end
  wire vblank_eff = LINE_ALIGN ? vb_line_d_q : vblank_2x_q2;
  wire vsync_eff  = LINE_ALIGN ? vs_line_d_q : vsync_2x_q2;

  megaphx_video_line_buffer #(
    .WIDTH_PIXELS(WIDTH_PIXELS),
    .LATCH_AT_LINE_START(LINE_ALIGN)
  ) u_line_buffer (
    .wr_clk_i(clk), .wr_rst_i(rst),
    .wr_valid_i(scan_pixel_valid_q), .wr_data_i(scan_pixel_rgb),
    .wr_line_done_i(scanout_line_done_q),
    .rd_clk_i(vclk2x_i), .rd_rst_i(vclk2x_rst_i),
    .rd_active_i(!hblank_2x_q2 && !vblank_eff),
    .rd_line_start_i(line_start_2x),
    .rd_data_o(rd_data)
  );

  logic crt_q1, crt_q2;
  always_ff @(posedge vclk2x_i) begin crt_q1 <= crt15k_i; crt_q2 <= crt_q1; end

  logic [23:0] rgb_dly [CRT_HSHIFT];
  logic [CRT_HSHIFT-1:0] hb_dly, vb_dly;
  logic [CRT_VSHIFT-1:0] vs_line_dly;
  always_ff @(posedge vclk2x_i) begin
    rgb_dly[0] <= rd_data;
    for (int k = 1; k < CRT_HSHIFT; k++) rgb_dly[k] <= rgb_dly[k-1];
    hb_dly <= {hb_dly[CRT_HSHIFT-2:0], hblank_2x_q2};
    vb_dly <= {vb_dly[CRT_HSHIFT-2:0], vblank_eff};
    if (line_start_2x) vs_line_dly <= {vs_line_dly[CRT_VSHIFT-2:0], vsync_eff};
  end

  always_ff @(posedge vclk2x_i) begin
    if (vclk2x_rst_i) begin
      hsync_o     <= 1'b0;
      vsync_o     <= 1'b0;
      hblank_o    <= 1'b0;
      vblank_o    <= 1'b0;
      pixel_rgb_o <= '0;
    end else begin
      hsync_o     <= hsync_2x_q2;
      vsync_o     <= crt_q2 ? vs_line_dly[CRT_VSHIFT-1] : vsync_eff;
      hblank_o    <= crt_q2 ? hb_dly[CRT_HSHIFT-1]      : hblank_2x_q2;
      vblank_o    <= crt_q2 ? vb_dly[CRT_HSHIFT-1]      : vblank_eff;
      pixel_rgb_o <= crt_q2 ? rgb_dly[CRT_HSHIFT-1]     : rd_data;
    end
  end

endmodule : megaphx_video_top

`default_nettype wire
