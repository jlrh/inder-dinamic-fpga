`default_nettype none

module megaphx_video_cdc_bridge (

  input  wire        vclk_i,
  input  wire        vclk_rst_i,
  input  wire         hsync_i,
  input  wire         vsync_i,
  input  wire         hblank_i,
  input  wire         vblank_i,
  input  wire  [23:0] pixel_rgb_i,

  input  wire         clk,
  output wire  [23:0] rgb_o,
  output wire         HS,
  output wire         VS,
  output wire         LHBL,
  output wire         LVBL,
  output wire         pxl_cen,
  output wire         pxl2_cen
);

  reg [23:0] rgb_q1, rgb_q2;
  reg        hs_q1, hs_q2, vs_q1, vs_q2, hb_q1, hb_q2, vb_q1, vb_q2;
  reg        vlv_q1, vlv_q2, vlv_q3;
  always @(posedge clk) begin
    rgb_q1 <= pixel_rgb_i; rgb_q2 <= rgb_q1;
    hs_q1  <= hsync_i;     hs_q2  <= hs_q1;
    vs_q1  <= vsync_i;     vs_q2  <= vs_q1;
    hb_q1  <= hblank_i;    hb_q2  <= hb_q1;
    vb_q1  <= vblank_i;    vb_q2  <= vb_q1;
    vlv_q1 <= vclk_i;      vlv_q2 <= vlv_q1;     vlv_q3 <= vlv_q2;
  end

  assign rgb_o = rgb_q2;
  assign HS    = hs_q2;
  assign VS    = vs_q2;
  assign LHBL  = ~hb_q2;
  assign LVBL  = ~vb_q2;

  assign pxl_cen  =  vlv_q2 & ~vlv_q3;
  assign pxl2_cen =  vlv_q2 ^  vlv_q3;

endmodule

`default_nettype wire
