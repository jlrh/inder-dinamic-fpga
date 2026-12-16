`default_nettype none

module tms34010_refresh (
  input  logic        clk,
  input  logic        rst,
  input  logic [1:0]  rr,
  input  logic        refcnt_load,
  input  logic [15:0] refcnt_wdata,

  output logic [15:0] refcnt,
  output logic [7:0]  refresh_row,
  output logic        refresh_req
);

  logic        count_enable;
  logic [13:0] count_step;
  logic        interval_underflow;
  logic [15:0] refcnt_d;

  logic [15:0] refcnt_q;

  always_comb begin
    count_enable = 1'b0;
    count_step   = 14'd0;

    unique case (rr)
      2'b00: begin
        count_enable = 1'b1;
        count_step   = 14'd2;
      end
      2'b01: begin
        count_enable = 1'b1;
        count_step   = 14'd1;
      end
      2'b10,
      2'b11: begin
        count_enable = 1'b0;
        count_step   = 14'd0;
      end
      default: begin
        count_enable = 1'b0;
        count_step   = 14'd0;
      end
    endcase
  end

  assign interval_underflow =
      count_enable && ({8'd0, refcnt_q[7:2]} < count_step);

  always_comb begin
    refcnt_d = refcnt_q;
    if (count_enable)
      refcnt_d[15:2] = refcnt_q[15:2] - count_step;
  end

  always_ff @(posedge clk) begin
    if (rst)
      refcnt_q <= 16'h0000;
    else if (refcnt_load)
      refcnt_q <= refcnt_wdata;
    else
      refcnt_q <= refcnt_d;
  end

  always_ff @(posedge clk) begin
    if (rst)
      refresh_req <= 1'b0;
    else if (refcnt_load)
      refresh_req <= 1'b0;
    else
      refresh_req <= interval_underflow;
  end

  assign refcnt      = refcnt_q;
  assign refresh_row = refcnt_q[15:8];

endmodule : tms34010_refresh

`default_nettype wire
