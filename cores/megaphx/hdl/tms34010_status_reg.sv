// Synthesis notes:

`default_nettype none
module tms34010_status_reg
  import tms34010_pkg::*;
(
  input  logic                  clk,
  input  logic                  rst,

  input  logic                  flag_update_en,
  input  alu_flags_t            flags_in,

  input  alu_flags_t            flag_update_mask,

  input  logic                  st_write_en,
  input  logic [DATA_WIDTH-1:0] st_write_data,

  output logic [DATA_WIDTH-1:0] st_o,
  output logic                  n_o,
  output logic                  c_o,
  output logic                  z_o,
  output logic                  v_o
);

  logic [DATA_WIDTH-1:0] st_q;

  always_ff @(posedge clk) begin
    if (rst) begin
      st_q <= ST_RESET_VALUE;
    end else if (st_write_en) begin
      st_q <= st_write_data;
    end else if (flag_update_en) begin
      if (flag_update_mask.n) st_q[ST_N_BIT] <= flags_in.n;
      if (flag_update_mask.c) st_q[ST_C_BIT] <= flags_in.c;
      if (flag_update_mask.z) st_q[ST_Z_BIT] <= flags_in.z;
      if (flag_update_mask.v) st_q[ST_V_BIT] <= flags_in.v;
    end
  end

  assign st_o = st_q;
  assign n_o  = st_q[ST_N_BIT];
  assign c_o  = st_q[ST_C_BIT];
  assign z_o  = st_q[ST_Z_BIT];
  assign v_o  = st_q[ST_V_BIT];

endmodule : tms34010_status_reg
`default_nettype wire
