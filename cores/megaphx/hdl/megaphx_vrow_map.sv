`default_nettype none

module megaphx_vrow_map #(
  parameter int unsigned SLOT_W = 11
)(
  input  wire              clk,

  input  wire [8:0]        a_otab_addr,
  input  wire              a_otab_we,
  input  wire [SLOT_W-1:0] a_otab_din,
  output wire [SLOT_W-1:0] a_otab_q,
  input  wire [SLOT_W-1:0] a_btab_addr,
  input  wire              a_btab_we,
  input  wire [SLOT_W-1:0] a_btab_din,
  output wire [SLOT_W-1:0] a_btab_q,
  input  wire [SLOT_W+3:0] a_dirty_addr,
  input  wire              a_dirty_we,
  input  wire [31:0]       a_dirty_din,
  output wire [31:0]       a_dirty_q,
  input  wire [SLOT_W-1:0] a_refc_addr,
  input  wire              a_refc_we,
  input  wire [10:0]       a_refc_din,
  output wire [10:0]       a_refc_q,
  input  wire [SLOT_W-1:0] a_cnt_addr,
  input  wire              a_cnt_we,
  input  wire [9:0]        a_cnt_din,
  output wire [9:0]        a_cnt_q,
  input  wire [SLOT_W-1:0] a_fstk_addr,
  input  wire              a_fstk_we,
  input  wire [SLOT_W-1:0] a_fstk_din,
  output wire [SLOT_W-1:0] a_fstk_q,

  input  wire [8:0]        b_otab_addr,
  output wire [SLOT_W-1:0] b_otab_q,
  input  wire [SLOT_W-1:0] b_btab_addr,
  output wire [SLOT_W-1:0] b_btab_q,
  input  wire [SLOT_W+3:0] b_dirty_addr,
  output wire [31:0]       b_dirty_q
);
  jtframe_dual_ram #(.DW(SLOT_W), .AW(9)) u_otab(
    .clk0(clk), .data0(a_otab_din), .addr0(a_otab_addr), .we0(a_otab_we), .q0(a_otab_q),
    .clk1(clk), .data1({SLOT_W{1'b0}}), .addr1(b_otab_addr), .we1(1'b0), .q1(b_otab_q)
  );

  jtframe_dual_ram #(.DW(SLOT_W), .AW(SLOT_W)) u_btab(
    .clk0(clk), .data0(a_btab_din), .addr0(a_btab_addr), .we0(a_btab_we), .q0(a_btab_q),
    .clk1(clk), .data1({SLOT_W{1'b0}}), .addr1(b_btab_addr), .we1(1'b0), .q1(b_btab_q)
  );

  jtframe_dual_ram #(.DW(32), .AW(SLOT_W+4)) u_dirty(
    .clk0(clk), .data0(a_dirty_din), .addr0(a_dirty_addr), .we0(a_dirty_we), .q0(a_dirty_q),
    .clk1(clk), .data1(32'd0),       .addr1(b_dirty_addr), .we1(1'b0),       .q1(b_dirty_q)
  );

  jtframe_ram #(.DW(11), .AW(SLOT_W)) u_refc(
    .clk(clk), .cen(1'b1), .data(a_refc_din), .addr(a_refc_addr), .we(a_refc_we), .q(a_refc_q)
  );

  jtframe_ram #(.DW(10), .AW(SLOT_W)) u_cnt(
    .clk(clk), .cen(1'b1), .data(a_cnt_din), .addr(a_cnt_addr), .we(a_cnt_we), .q(a_cnt_q)
  );

  jtframe_ram #(.DW(SLOT_W), .AW(SLOT_W)) u_fstk(
    .clk(clk), .cen(1'b1), .data(a_fstk_din), .addr(a_fstk_addr), .we(a_fstk_we), .q(a_fstk_q)
  );
endmodule

`default_nettype wire
