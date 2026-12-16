`default_nettype none
module tms34010_regfile
  import tms34010_pkg::*;
(
  input  logic                  clk,
  input  logic                  rst,

  input  reg_file_t             rs1_file,
  input  reg_idx_t              rs1_idx,
  output logic [DATA_WIDTH-1:0] rs1_data,

  input  reg_file_t             rs2_file,
  input  reg_idx_t              rs2_idx,
  output logic [DATA_WIDTH-1:0] rs2_data,

  input  reg_file_t             rs3_file,
  input  reg_idx_t              rs3_idx,
  output logic [DATA_WIDTH-1:0] rs3_data,

  input  logic                  wr_en,
  input  reg_file_t             wr_file,
  input  reg_idx_t              wr_idx,
  input  logic [DATA_WIDTH-1:0] wr_data,

  output logic [DATA_WIDTH-1:0] sp_o
);

  logic [DATA_WIDTH-1:0] a_regs [0:14];
  logic [DATA_WIDTH-1:0] b_regs [0:14];
  logic [DATA_WIDTH-1:0] sp_q;

  always_comb begin
    if (rs1_idx == REG_SP_IDX) begin
      rs1_data = sp_q;
    end else if (rs1_file == REG_FILE_B) begin
      rs1_data = b_regs[rs1_idx];
    end else begin
      rs1_data = a_regs[rs1_idx];
    end
  end

  always_comb begin
    if (rs2_idx == REG_SP_IDX) begin
      rs2_data = sp_q;
    end else if (rs2_file == REG_FILE_B) begin
      rs2_data = b_regs[rs2_idx];
    end else begin
      rs2_data = a_regs[rs2_idx];
    end
  end

  always_comb begin
    if (rs3_idx == REG_SP_IDX) begin
      rs3_data = sp_q;
    end else if (rs3_file == REG_FILE_B) begin
      rs3_data = b_regs[rs3_idx];
    end else begin
      rs3_data = a_regs[rs3_idx];
    end
  end

  always_ff @(posedge clk) begin
    if (rst) begin

      for (int unsigned i = 0; i < 15; i++) begin
        a_regs[i] <= '0;
      end
      for (int unsigned i = 0; i < 15; i++) begin
        b_regs[i] <= '0;
      end
      sp_q <= '0;
    end else if (wr_en) begin
      if (wr_idx == REG_SP_IDX) begin
        sp_q <= wr_data;
      end else if (wr_file == REG_FILE_B) begin
        b_regs[wr_idx] <= wr_data;
      end else begin
        a_regs[wr_idx] <= wr_data;
      end
    end
  end

  assign sp_o = sp_q;

endmodule : tms34010_regfile
`default_nettype wire
