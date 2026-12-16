`default_nettype none
module tms34010_divider
  import tms34010_pkg::*;
(
  input  logic                      clk,
  input  logic                      rst,
  input  logic                      start,
  input  logic [2*DATA_WIDTH-1:0]   dividend,
  input  logic [DATA_WIDTH-1:0]     divisor,
  output logic                      busy,
  output logic                      done,
  output logic [DATA_WIDTH-1:0]     quotient,
  output logic [DATA_WIDTH-1:0]     remainder,
  output logic                      overflow
);

  typedef enum logic [1:0] {
    DIV_IDLE = 2'd0,
    DIV_RUN  = 2'd1,
    DIV_DONE = 2'd2
  } div_state_t;
  div_state_t            st_q;

  logic [DATA_WIDTH:0]   rem_q;
  logic [DATA_WIDTH-1:0] quot_q;
  logic [DATA_WIDTH-1:0] dvd_lo_q;
  logic [DATA_WIDTH-1:0] divisor_q;
  logic                  ovf_q;
  logic [SHIFT_AMOUNT_WIDTH:0] iter_q;

  logic [DATA_WIDTH:0] shifted, divisor_ext;
  assign divisor_ext = {1'b0, divisor_q};
  assign shifted     = {rem_q[DATA_WIDTH-1:0], dvd_lo_q[DATA_WIDTH-1]};

  logic start_overflow;
  assign start_overflow = (divisor == '0)
                       || (dividend[2*DATA_WIDTH-1:DATA_WIDTH] >= divisor);

  always_ff @(posedge clk) begin
    if (rst) begin
      st_q      <= DIV_IDLE;
      rem_q     <= '0;
      quot_q    <= '0;
      dvd_lo_q  <= '0;
      divisor_q <= '0;
      ovf_q     <= 1'b0;
      iter_q    <= '0;
    end else begin
      unique case (st_q)
        DIV_IDLE: begin
          if (start) begin
            divisor_q <= divisor;
            ovf_q     <= start_overflow;
            rem_q     <= {1'b0, dividend[2*DATA_WIDTH-1:DATA_WIDTH]};
            dvd_lo_q  <= dividend[DATA_WIDTH-1:0];
            quot_q    <= '0;
            iter_q    <= '0;
            st_q      <= start_overflow ? DIV_DONE : DIV_RUN;
          end
        end
        DIV_RUN: begin
          if (shifted >= divisor_ext) begin
            rem_q  <= shifted - divisor_ext;
            quot_q <= {quot_q[DATA_WIDTH-2:0], 1'b1};
          end else begin
            rem_q  <= shifted;
            quot_q <= {quot_q[DATA_WIDTH-2:0], 1'b0};
          end
          dvd_lo_q <= {dvd_lo_q[DATA_WIDTH-2:0], 1'b0};
          iter_q   <= iter_q + 1'b1;

          if (iter_q == ($bits(iter_q))'(DATA_WIDTH - 1)) st_q <= DIV_DONE;
        end
        DIV_DONE: begin
          st_q <= DIV_IDLE;
        end
        default: st_q <= DIV_IDLE;
      endcase
    end
  end

  assign busy      = (st_q != DIV_IDLE);
  assign done      = (st_q == DIV_DONE);
  assign quotient  = quot_q;
  assign remainder = rem_q[DATA_WIDTH-1:0];
  assign overflow  = ovf_q;

endmodule : tms34010_divider
`default_nettype wire
