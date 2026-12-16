// Synthesis notes:

`default_nettype none
module tms34010_pc
  import tms34010_pkg::*;
#(
  parameter logic [ADDR_WIDTH-1:0] RESET_VALUE = RESET_PC
)(
  input  logic                            clk,
  input  logic                            rst,

  input  logic                            load_en,
  input  logic [ADDR_WIDTH-1:0]           load_value,

  input  logic                            advance_en,
  input  logic [PC_ADVANCE_WIDTH-1:0]     advance_amount,

  output logic [ADDR_WIDTH-1:0]           pc_o
);

  logic [ADDR_WIDTH-1:0] pc_q;
  logic [ADDR_WIDTH-1:0] pc_d;

  always_ff @(posedge clk) begin
    if (rst) begin
      pc_q <= RESET_VALUE;
    end else begin
      pc_q <= pc_d;
    end
  end

  logic [ADDR_WIDTH-1:0] advance_ext;
  assign advance_ext = {{(ADDR_WIDTH - PC_ADVANCE_WIDTH){1'b0}}, advance_amount};

  always_comb begin

    pc_d = pc_q;
    if (load_en) begin
      pc_d = load_value;
    end else if (advance_en) begin
      pc_d = pc_q + advance_ext;
    end
  end

  assign pc_o = pc_q;

endmodule : tms34010_pc
`default_nettype wire
