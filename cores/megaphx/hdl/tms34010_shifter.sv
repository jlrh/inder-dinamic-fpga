// Synthesis notes:

`default_nettype none
module tms34010_shifter
  import tms34010_pkg::*;
(
  input  shift_op_t                       op,
  input  logic [DATA_WIDTH-1:0]           a,
  input  logic [SHIFT_AMOUNT_WIDTH-1:0]   amount,

  output logic [DATA_WIDTH-1:0]           result,
  output alu_flags_t                      flags
);

  logic [SHIFT_AMOUNT_WIDTH:0] amount_w6;
  logic [SHIFT_AMOUNT_WIDTH:0] complement_w6;
  localparam logic [SHIFT_AMOUNT_WIDTH:0] TOP_BIT_INDEX =
    (SHIFT_AMOUNT_WIDTH + 1)'(DATA_WIDTH - 1);
  assign amount_w6     = {1'b0, amount};
  assign complement_w6 = 6'd32 - amount_w6;

  logic [SHIFT_AMOUNT_WIDTH-1:0] left_carry_idx;
  logic [SHIFT_AMOUNT_WIDTH-1:0] right_carry_idx;
  assign left_carry_idx  = complement_w6[SHIFT_AMOUNT_WIDTH-1:0];
  assign right_carry_idx = amount - 5'd1;

  logic [DATA_WIDTH-1:0] sla_sign_diff;
  logic [DATA_WIDTH-1:0] sla_overflow_bits;
  assign sla_sign_diff     = a ^ {DATA_WIDTH{a[DATA_WIDTH-1]}};
  assign sla_overflow_bits = sla_sign_diff
                           >> (TOP_BIT_INDEX - amount_w6);

  logic [DATA_WIDTH-1:0]        left;
  logic [DATA_WIDTH-1:0]        right_l;
  logic signed [DATA_WIDTH-1:0] right_a;
  logic [DATA_WIDTH-1:0]        right_comp;
  logic [DATA_WIDTH-1:0]        left_comp;

  assign left       = a << amount;
  assign right_l    = a >> amount;
  assign right_a    = $signed(a) >>> amount;
  assign right_comp = a >> complement_w6;
  assign left_comp  = a << complement_w6;

  always_comb begin

    result  = a;
    flags.n = a[DATA_WIDTH-1];
    flags.c = 1'b0;
    flags.z = (a == '0);
    flags.v = 1'b0;

    if (amount != '0) begin
      unique case (op)
        SHIFT_OP_SLL: begin
          result  = left;
          flags.c = a[left_carry_idx];
        end
        SHIFT_OP_SLA: begin
          result  = left;
          flags.c = a[left_carry_idx];
          flags.v = |sla_overflow_bits;
        end
        SHIFT_OP_SRL: begin
          result  = right_l;
          flags.c = a[right_carry_idx];
        end
        SHIFT_OP_SRA: begin
          result  = right_a;
          flags.c = a[right_carry_idx];
        end
        SHIFT_OP_RL: begin
          result  = left | right_comp;
          flags.c = a[left_carry_idx];
        end
        SHIFT_OP_RR: begin
          result  = right_l | left_comp;
          flags.c = a[right_carry_idx];
        end
        default: ;
      endcase

      flags.n = result[DATA_WIDTH-1];
      flags.z = (result == '0);
    end
  end

endmodule : tms34010_shifter
`default_nettype wire
