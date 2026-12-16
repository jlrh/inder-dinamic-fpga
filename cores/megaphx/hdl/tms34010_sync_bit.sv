`default_nettype none

module tms34010_sync_bit #(
  parameter logic RESET_VALUE = 1'b0
)(
  input  logic clk,
  input  logic rst,
  input  logic async_i,
  output logic sync_o
);

  (* preserve, useioff = 0,
     altera_attribute = "-name SYNCHRONIZER_IDENTIFICATION \"FORCED IF ASYNCHRONOUS\"" *)
  logic [1:0] sync_q;

  always_ff @(posedge clk) begin
    if (rst) begin
      sync_q <= {2{RESET_VALUE}};
    end else begin
      sync_q[0] <= async_i;
      sync_q[1] <= sync_q[0];
    end
  end

  assign sync_o = sync_q[1];

endmodule : tms34010_sync_bit

`default_nettype wire
