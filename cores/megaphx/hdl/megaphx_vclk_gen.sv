`default_nettype none

module megaphx_vclk_gen #(
  parameter int unsigned STEP     = 32'd596_523_236,
  parameter int unsigned STEP2    = 32'd1_193_046_472,

  parameter int unsigned STEP_15K  = 32'd562_036_736,
  parameter int unsigned STEP2_15K = 32'd1_124_073_472,

  parameter bit          FREE_RUN = 1'b0
)(
  input  wire  clk,
  input  wire  rst,
  input  wire  crt15k_i,
  output wire  vclk_i,
  output wire  vclk_rst_i,
  output wire  vclk2x_i,
  output wire  vclk2x_rst_i
);

  reg  [31:0] acc    = 32'd0;
  reg         vclk_r = 1'b0;
  reg  crt15k_q1 = 1'b0, crt15k_q2 = 1'b0;
  always @(posedge clk) begin crt15k_q1 <= crt15k_i; crt15k_q2 <= crt15k_q1; end
  wire [31:0] step_now  = crt15k_q2 ? STEP_15K  : STEP;
  wire [31:0] step2_now = crt15k_q2 ? STEP2_15K : STEP2;

  wire [32:0] sum = {1'b0, acc} + {1'b0, step_now};

  reg  [31:0] acc2     = 32'd0;
  reg         vclk2x_r = 1'b0;
  wire [32:0] sum2 = {1'b0, acc2} + {1'b0, step2_now};

  generate
    if (FREE_RUN) begin : gen_free_run

      always @(posedge clk) begin
        acc <= sum[31:0];
        if (sum[32]) vclk_r <= ~vclk_r;
        acc2 <= sum2[31:0];
        if (sum2[32]) vclk2x_r <= ~vclk2x_r;
      end
    end else begin : gen_gated
      always @(posedge clk or posedge rst) begin
        if (rst) begin
          acc      <= '0;
          vclk_r   <= 1'b0;
          acc2     <= '0;
          vclk2x_r <= 1'b0;
        end else begin
          acc <= sum[31:0];
          if (sum[32]) vclk_r <= ~vclk_r;
          acc2 <= sum2[31:0];
          if (sum2[32]) vclk2x_r <= ~vclk2x_r;
        end
      end
    end
  endgenerate
  assign vclk_i   = vclk_r;
  assign vclk2x_i = vclk2x_r;

  reg vrst_q1 = 1'b1, vrst_q2 = 1'b1;
  always @(posedge vclk_i or posedge rst) begin
    if (rst) begin
      vrst_q1 <= 1'b1;
      vrst_q2 <= 1'b1;
    end else begin
      vrst_q1 <= 1'b0;
      vrst_q2 <= vrst_q1;
    end
  end
  assign vclk_rst_i = vrst_q2;

  reg vrst2x_q1 = 1'b1, vrst2x_q2 = 1'b1;
  always @(posedge vclk2x_i or posedge rst) begin
    if (rst) begin
      vrst2x_q1 <= 1'b1;
      vrst2x_q2 <= 1'b1;
    end else begin
      vrst2x_q1 <= 1'b0;
      vrst2x_q2 <= vrst2x_q1;
    end
  end
  assign vclk2x_rst_i = vrst2x_q2;

endmodule

`default_nettype wire
