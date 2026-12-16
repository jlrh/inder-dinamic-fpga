// Synthesis notes:

`default_nettype none
module tms34010_alu
  import tms34010_pkg::*;
(
  input  alu_op_t                 op,
  input  logic [DATA_WIDTH-1:0]   a,
  input  logic [DATA_WIDTH-1:0]   b,
  input  logic                    cin,

  output logic [DATA_WIDTH-1:0]   result,
  output alu_flags_t              flags
);

  logic [DATA_WIDTH:0]   add_ext;
  logic [DATA_WIDTH:0]   sub_ext;
  logic [DATA_WIDTH-1:0] not_b;
  logic                  add_cin;
  logic                  sub_cin;

  assign not_b   = ~b;
  assign add_cin = (op == ALU_OP_ADDC) ? cin : 1'b0;
  assign sub_cin = (op == ALU_OP_SUBB) ? !cin : 1'b1;
  assign add_ext = {1'b0, a} + {1'b0, b}     + {{DATA_WIDTH{1'b0}}, add_cin};
  assign sub_ext = {1'b0, a} + {1'b0, not_b} + {{DATA_WIDTH{1'b0}}, sub_cin};

  logic [DATA_WIDTH-1:0] add_result;
  logic [DATA_WIDTH-1:0] sub_result;
  logic [DATA_WIDTH-1:0] neg_result;
  logic [DATA_WIDTH:0]   neg_ext;
  logic [DATA_WIDTH-1:0] not_a;

  assign add_result = add_ext[DATA_WIDTH-1:0];
  assign sub_result = sub_ext[DATA_WIDTH-1:0];
  assign not_a      = ~a;

  assign neg_ext    = {1'b0, {DATA_WIDTH{1'b0}}} + {1'b0, not_a} + 33'd1;
  assign neg_result = neg_ext[DATA_WIDTH-1:0];

  always_comb begin

    result    = '0;
    flags.n   = 1'b0;
    flags.c   = 1'b0;
    flags.z   = 1'b0;
    flags.v   = 1'b0;

    unique case (op)
      ALU_OP_ADD, ALU_OP_ADDC: begin
        result   = add_result;
        flags.n  = add_result[DATA_WIDTH-1];
        flags.z  = (add_result == '0);
        flags.c  = add_ext[DATA_WIDTH];
        flags.v  = (a[DATA_WIDTH-1] == b[DATA_WIDTH-1])
                && (add_result[DATA_WIDTH-1] != a[DATA_WIDTH-1]);
      end

      ALU_OP_SUB, ALU_OP_SUBB, ALU_OP_CMP: begin
        result   = sub_result;
        flags.n  = sub_result[DATA_WIDTH-1];
        flags.z  = (sub_result == '0);

        flags.c  = !sub_ext[DATA_WIDTH];
        flags.v  = (a[DATA_WIDTH-1] != b[DATA_WIDTH-1])
                && (sub_result[DATA_WIDTH-1] != a[DATA_WIDTH-1]);
      end

      ALU_OP_NEG: begin
        result   = neg_result;
        flags.n  = neg_result[DATA_WIDTH-1];
        flags.z  = (neg_result == '0);

        flags.c  = !neg_ext[DATA_WIDTH];

        flags.v  = (a[DATA_WIDTH-1])
                && (neg_result[DATA_WIDTH-1]);
      end

      ALU_OP_AND: begin
        result  = a & b;
        flags.n = result[DATA_WIDTH-1];
        flags.z = (result == '0);
      end

      ALU_OP_ANDN: begin
        result  = a & ~b;
        flags.n = result[DATA_WIDTH-1];
        flags.z = (result == '0);
      end

      ALU_OP_OR: begin
        result  = a | b;
        flags.n = result[DATA_WIDTH-1];
        flags.z = (result == '0);
      end

      ALU_OP_XOR: begin
        result  = a ^ b;
        flags.n = result[DATA_WIDTH-1];
        flags.z = (result == '0);
      end

      ALU_OP_NOT: begin
        result  = ~a;
        flags.n = result[DATA_WIDTH-1];
        flags.z = (result == '0);
      end

      ALU_OP_PASS_A: begin
        result  = a;
        flags.n = a[DATA_WIDTH-1];
        flags.z = (a == '0);
      end

      ALU_OP_PASS_B: begin
        result  = b;
        flags.n = b[DATA_WIDTH-1];
        flags.z = (b == '0);
      end

      ALU_OP_ABS: begin

        result   = neg_result[DATA_WIDTH-1] ? a : neg_result;
        flags.n  = neg_result[DATA_WIDTH-1];
        flags.z  = (a == '0);
        flags.c  = 1'b0;
        flags.v  = (a == 32'h8000_0000);
      end

      default: begin

      end
    endcase
  end

endmodule : tms34010_alu
`default_nettype wire
