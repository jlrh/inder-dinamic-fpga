`default_nettype none

module megaphx_video_line_buffer #(
  parameter int unsigned WIDTH_PIXELS = 338,

  parameter bit          LATCH_AT_LINE_START = 1'b0
)(

  input  logic        wr_clk_i,
  input  logic        wr_rst_i,
  input  logic         wr_valid_i,
  input  logic [23:0]  wr_data_i,
  input  logic         wr_line_done_i,

  input  logic        rd_clk_i,
  input  logic        rd_rst_i,
  input  logic         rd_active_i,
  input  logic         rd_line_start_i,
  output logic [23:0]  rd_data_o
);

  localparam int unsigned ADDR_W = $clog2(WIDTH_PIXELS);

  // Quartus la dejo sin inferir ("asynchronous read logic"). Direccion = {mitad, columna}.
  wire [23:0] mem_q;

  logic [ADDR_W-1:0] wr_addr_q;
  logic              wr_buf_sel_q;
  logic              rd_buf_sel_q;

  always_ff @(posedge wr_clk_i) begin
    if (wr_rst_i) begin
      wr_addr_q    <= '0;
      wr_buf_sel_q <= 1'b0;
      rd_buf_sel_q <= 1'b1;
    end else begin
      if (wr_valid_i) begin
        wr_addr_q <= wr_addr_q + 1'b1;
      end
      if (wr_line_done_i) begin
        rd_buf_sel_q <= wr_buf_sel_q;
        wr_buf_sel_q <= ~wr_buf_sel_q;
        wr_addr_q    <= '0;
      end
    end
  end

  (* ASYNC_REG = "TRUE" *) logic rd_buf_sel_meta_q, rd_buf_sel_sync_q;
  always_ff @(posedge rd_clk_i) begin
    if (rd_rst_i) begin
      rd_buf_sel_meta_q <= 1'b0;
      rd_buf_sel_sync_q <= 1'b0;
    end else begin
      rd_buf_sel_meta_q <= rd_buf_sel_q;
      rd_buf_sel_sync_q <= rd_buf_sel_meta_q;
    end
  end

  logic rd_buf_sel_hold_q;
  always_ff @(posedge rd_clk_i) begin
    if (rd_rst_i) rd_buf_sel_hold_q <= 1'b0;
    else if (LATCH_AT_LINE_START ? rd_line_start_i : !rd_active_i) rd_buf_sel_hold_q <= rd_buf_sel_sync_q;
  end

  logic [ADDR_W-1:0] rd_addr_q;

  wire [ADDR_W-1:0] rd_addr_nxt = (rd_addr_q == ADDR_W'(WIDTH_PIXELS - 1)) ? rd_addr_q : rd_addr_q + 1'b1;
  wire [ADDR_W-1:0] rd_addr_eff = rd_active_i ? rd_addr_nxt : '0;

  jtframe_dual_ram #(.DW(24), .AW(ADDR_W + 1)) u_mem(
    .clk0 ( wr_clk_i                      ),
    .data0( wr_data_i                     ),
    .addr0( {wr_buf_sel_q, wr_addr_q}     ),
    .we0  ( wr_valid_i & ~wr_rst_i        ),
    .q0   (                               ),
    .clk1 ( rd_clk_i                      ),
    .data1( 24'd0                         ),
    .addr1( {rd_buf_sel_hold_q, rd_addr_eff}),
    .we1  ( 1'b0                          ),
    .q1   ( mem_q                         )
  );
  assign rd_data_o = mem_q;

  always_ff @(posedge rd_clk_i) begin
    if (rd_rst_i) rd_addr_q <= '0;
    else          rd_addr_q <= rd_addr_eff;
  end

endmodule : megaphx_video_line_buffer

`default_nettype wire
