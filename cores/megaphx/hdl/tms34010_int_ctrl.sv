`default_nettype none
module tms34010_int_ctrl
  import tms34010_pkg::*;
(
  input  logic [15:0]            intpend,
  input  logic [15:0]            intenb,
  input  logic                   ie,

  output logic                   int_req,
  output logic [ADDR_WIDTH-1:0]  int_vector
);

  logic [15:0] active;
  assign active = intpend & intenb;

  assign int_req = ie && (active[INT_HI_BIT] || active[INT_DI_BIT] ||
                          active[INT_WV_BIT] || active[INT_X1_BIT] ||
                          active[INT_X2_BIT]);

  always_comb begin
    if      (active[INT_HI_BIT]) int_vector = INT_VEC_HI;
    else if (active[INT_DI_BIT]) int_vector = INT_VEC_DI;
    else if (active[INT_WV_BIT]) int_vector = INT_VEC_WV;
    else if (active[INT_X1_BIT]) int_vector = INT_VEC_X1;
    else if (active[INT_X2_BIT]) int_vector = INT_VEC_X2;
    else                         int_vector = INT_VEC_HI;
  end

endmodule : tms34010_int_ctrl

`default_nettype wire
