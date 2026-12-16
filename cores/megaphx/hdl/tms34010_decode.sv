// Synthesis notes:

`default_nettype none
module tms34010_decode
  import tms34010_pkg::*;
(
  input  instr_word_t    instr,
  output decoded_instr_t decoded
);

  logic [9:0] top10;
  logic [6:0] top7;
  logic [5:0] top6;
  assign top10 = instr[INSTR_WORD_WIDTH-1:6];
  assign top7  = instr[INSTR_WORD_WIDTH-1:9];
  assign top6  = instr[INSTR_WORD_WIDTH-1:10];

  logic architectural_illegal;
  assign architectural_illegal =
       (instr[15:8] == 8'h02)
    || (instr[15:8] == 8'h04)
    || (instr[15:8] == 8'h08)
    || (instr[15:8] == 8'h0A)
    || (instr[15:8] == 8'h0C)
    || (instr[15:8] == 8'h0E)
    || (instr[15:10] == 6'b00_1101)
    || (instr[15:12] == 4'h7)
    || (instr[15:9] == 7'b100_1111)
    || (instr[15:9] == 7'b101_1111)
    || ((instr[15:11] == 5'b110_11) && (instr[10:8] != 3'b111))
    || (instr[15:9] == 7'b111_1111);

  localparam logic [9:0] MOVI_TOP10   = 10'b00_0010_0111;
  localparam logic [5:0] MOVK_TOP6    = 6'b00_0110;

  localparam logic [5:0] ADDK_TOP6    = 6'b00_0100;
  localparam logic [5:0] SUBK_TOP6    = 6'b00_0101;

  localparam logic [8:0] UNARY_TOP9    = 9'b0000_0011_1;

  localparam logic [10:0] ADDI_IW_TOP11 = 11'b0000_1011_000;
  localparam logic [10:0] SUBI_IW_TOP11 = 11'b0000_1011_111;
  localparam logic [10:0] CMPI_IW_TOP11 = 11'b0000_1011_010;

  localparam logic [5:0] SLA_K_TOP6  = 6'b001000;
  localparam logic [5:0] SLL_K_TOP6  = 6'b001001;
  localparam logic [5:0] SRA_K_TOP6  = 6'b001010;
  localparam logic [5:0] SRL_K_TOP6  = 6'b001011;
  localparam logic [5:0] RL_K_TOP6   = 6'b001100;

  localparam logic [10:0] ADDI_IL_TOP11 = 11'b0000_1011_001;
  localparam logic [10:0] CMPI_IL_TOP11 = 11'b0000_1011_011;
  localparam logic [10:0] ANDI_IL_TOP11 = 11'b0000_1011_100;
  localparam logic [10:0] ORI_IL_TOP11  = 11'b0000_1011_101;
  localparam logic [10:0] XORI_IL_TOP11 = 11'b0000_1011_110;
  localparam logic [10:0] SUBI_IL_TOP11 = 11'b0000_1101_000;

  localparam logic [5:0] MOVE_RR_TOP6 = 6'b010011;

  localparam logic [5:0] MOVE_STORE_TOP6 = 6'b100000;
  localparam logic [5:0] MOVE_LOAD_TOP6  = 6'b100001;
  localparam logic [5:0] MOVE_M2M_TOP6   = 6'b100010;

  localparam logic [5:0] MOVE_M2M_POSTINC_TOP6 = 6'b100110;
  localparam logic [5:0] MOVE_M2M_PREDEC_TOP6  = 6'b101010;

  localparam logic [5:0] MOVE_OFF_STORE_TOP6 = 6'b101100;
  localparam logic [5:0] MOVE_OFF_LOAD_TOP6  = 6'b101101;

  localparam logic [5:0] MOVE_OFF_M2M_PI_TOP6 = 6'b110100;

  localparam logic [5:0] MOVE_ABS_M2M_PI_TOP6 = 6'b110101;

  localparam logic [5:0] MOVE_STORE_POSTINC_TOP6 = 6'b100100;
  localparam logic [5:0] MOVE_LOAD_POSTINC_TOP6  = 6'b100101;
  localparam logic [5:0] MOVE_STORE_PREDEC_TOP6  = 6'b101000;
  localparam logic [5:0] MOVE_LOAD_PREDEC_TOP6   = 6'b101001;

  localparam logic [6:0] MOVB_STORE_TOP7    = 7'b1000_110;
  localparam logic [6:0] MOVB_LOAD_TOP7     = 7'b1000_111;
  localparam logic [6:0] MOVB_M2M_TOP7      = 7'b1001_110;
  localparam logic [6:0] MOVB_OFF_STORE_TOP7 = 7'b1010_110;
  localparam logic [6:0] MOVB_OFF_LOAD_TOP7  = 7'b1010_111;
  localparam logic [6:0] MOVB_OFF_M2M_TOP7   = 7'b1011_110;

  localparam logic [5:0] MOVE_OFF_M2M_TOP6   = 6'b101110;
  localparam instr_word_t MOVB_ABS_M2M_OPCODE = 16'h0340;

  localparam instr_word_t MOVE_ABS_M2M_MASK   = 16'hFDFF;
  localparam instr_word_t MOVE_ABS_M2M_OPCODE = 16'h05C0;

  localparam logic [6:0] PIXT_STORE_TOP7 = 7'b1111_100;
  localparam logic [6:0] PIXT_LOAD_TOP7  = 7'b1111_101;
  localparam logic [6:0] PIXT_M2M_TOP7   = 7'b1111_110;

  localparam logic [6:0] PIXT_XY_STORE_TOP7 = 7'b1111_000;
  localparam logic [6:0] PIXT_XY_LOAD_TOP7  = 7'b1111_001;
  localparam logic [6:0] PIXT_XY_M2M_TOP7   = 7'b1111_010;

  localparam logic [6:0] MOVX_TOP7    = 7'b1110_110;
  localparam logic [6:0] MOVY_TOP7    = 7'b1110_111;

  localparam logic [6:0] CVXYL_TOP7   = 7'b1110_100;

  localparam logic [6:0] ADDXY_TOP7   = 7'b1110_000;
  localparam logic [6:0] SUBXY_TOP7   = 7'b1110_001;

  localparam logic [6:0] DRAV_TOP7    = 7'b1111_011;

  localparam logic [6:0] CMPXY_TOP7   = 7'b1110_010;

  localparam logic [6:0] CPW_TOP7     = 7'b1110_011;

  localparam logic [6:0] MPYS_TOP7    = 7'b0101_110;
  localparam logic [6:0] MPYU_TOP7    = 7'b0101_111;

  localparam logic [6:0] DIVU_TOP7    = 7'b0101_101;

  localparam logic [6:0] MODU_TOP7    = 7'b0110_111;

  localparam logic [6:0] DIVS_TOP7    = 7'b0101_100;
  localparam logic [6:0] MODS_TOP7    = 7'b0110_110;
  localparam logic [6:0] ADD_RR_TOP7  = 7'b0100_000;
  localparam logic [6:0] ADDC_RR_TOP7 = 7'b0100_001;
  localparam logic [6:0] SUB_RR_TOP7  = 7'b0100_010;
  localparam logic [6:0] SUBB_RR_TOP7 = 7'b0100_011;
  localparam logic [6:0] AND_RR_TOP7  = 7'b0101_000;
  localparam logic [6:0] ANDN_RR_TOP7 = 7'b0101_001;
  localparam logic [6:0] OR_RR_TOP7   = 7'b0101_010;
  localparam logic [6:0] XOR_RR_TOP7  = 7'b0101_011;
  localparam logic [6:0] CMP_RR_TOP7  = 7'b0100_100;

  localparam instr_word_t PUSHST_OPCODE = 16'h01E0;

  localparam instr_word_t POPST_OPCODE  = 16'h01C0;

  localparam logic [10:0] CALL_RS_TOP11 = 11'b0000_1001_001;

  localparam instr_word_t RETI_OPCODE   = 16'h0940;

  localparam logic [10:0] TRAP_TOP11      = 11'b0000_1001_000;

  localparam logic [10:0] MMTM_TOP11      = 11'b0000_1001_100;

  localparam logic [10:0] MMFM_TOP11      = 11'b0000_1001_101;

  localparam instr_word_t CALLA_OPCODE  = 16'h0D5F;

  localparam instr_word_t CALLR_OPCODE  = 16'h0D3F;

  localparam logic [10:0] RETS_TOP11    = 11'b0000_1001_011;

  localparam instr_word_t DINT_OPCODE = 16'h0360;
  localparam instr_word_t EINT_OPCODE = 16'h0D60;

  localparam logic [5:0] EXGF_TOP6  = 6'b110101;

  localparam logic [5:0] SETF_TOP6  = 6'b000001;

  localparam logic [6:0] LMO_RR_TOP7  = 7'b0110_101;

  localparam logic [6:0] SLA_RR_TOP7  = 7'b0110_000;
  localparam logic [6:0] SLL_RR_TOP7  = 7'b0110_001;
  localparam logic [6:0] SRA_RR_TOP7  = 7'b0110_010;
  localparam logic [6:0] SRL_RR_TOP7  = 7'b0110_011;
  localparam logic [6:0] RL_RR_TOP7   = 7'b0110_100;

  localparam logic [3:0] JRCC_TOP4 = 4'b1100;

  localparam instr_word_t NOP_OPCODE = 16'h0300;
  localparam instr_word_t EMU_OPCODE = 16'h0100;

  localparam logic [10:0] JUMP_RS_TOP11 = 11'b0000_0001_011;

  localparam logic [10:0] DSJ_TOP11   = 11'b0000_1101_100;
  localparam logic [10:0] DSJEQ_TOP11 = 11'b0000_1101_101;
  localparam logic [10:0] DSJNE_TOP11 = 11'b0000_1101_110;

  localparam instr_word_t CLRC_OPCODE   = 16'h0320;
  localparam instr_word_t SETC_OPCODE   = 16'h0DE0;
  localparam logic [10:0] GETST_TOP11   = 11'b0000_0001_100;
  localparam logic [10:0] PUTST_TOP11   = 11'b0000_0001_101;

  localparam logic [10:0] GETPC_TOP11   = 11'b0000_0001_010;
  localparam logic [10:0] EXGPC_TOP11   = 11'b0000_0001_001;
  localparam logic [10:0] REV_TOP11     = 11'b0000_0000_001;

  localparam logic [5:0] BTST_K_TOP6   = 6'b000111;
  localparam logic [6:0] BTST_RR_TOP7  = 7'b0100_101;

  localparam logic [4:0]  DSJS_TOP5  = 5'b0011_1;

  reg_idx_t rs_idx_from_instr;
  assign rs_idx_from_instr = instr[8:5];

  logic [10:0] top11;
  assign top11 = instr[INSTR_WORD_WIDTH-1:5];

  reg_file_t reg_file_from_instr;
  reg_idx_t  reg_idx_from_instr;
  assign reg_file_from_instr = reg_file_t'(instr[4]);
  assign reg_idx_from_instr  = instr[3:0];

  always_comb begin

    decoded.illegal         = 1'b1;
    decoded.illegal_trap    = architectural_illegal;
    decoded.iclass          = INSTR_ILLEGAL;
    decoded.rd_file         = REG_FILE_A;
    decoded.rd_idx          = '0;
    decoded.rs_idx          = '0;
    decoded.needs_imm16     = 1'b0;
    decoded.needs_imm32     = 1'b0;
    decoded.needs_imm64     = 1'b0;
    decoded.imm_sign_extend = 1'b0;
    decoded.alu_op          = ALU_OP_PASS_A;

    decoded.rs_file         = reg_file_from_instr;
    decoded.move_mode       = MV_ADDR_NONE;
    decoded.force_byte      = 1'b0;
    decoded.force_pixel     = 1'b0;
    decoded.xy_addr         = 1'b0;
    decoded.blt_src_xy      = 1'b0;
    decoded.blt_dst_xy      = 1'b0;
    decoded.blt_binary      = 1'b0;
    decoded.shift_op        = SHIFT_OP_SLL;
    decoded.use_shifter     = 1'b0;
    decoded.k5              = '0;
    decoded.branch_cc       = '0;
    decoded.wb_reg_en       = 1'b0;
    decoded.wb_flags_en     = 1'b0;

    decoded.wb_flag_mask    = '{n: 1'b1, c: 1'b1, z: 1'b1, v: 1'b1};
    decoded.needs_memory_op = 1'b0;

    if (top10 == MOVI_TOP10 && instr[5] == 1'b0) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVI_IW;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.needs_imm16     = 1'b1;
      decoded.needs_imm32     = 1'b0;
      decoded.imm_sign_extend = 1'b1;
      decoded.alu_op          = ALU_OP_PASS_B;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
      decoded.wb_flag_mask    = '{n: 1'b1, c: 1'b0, z: 1'b1, v: 1'b1};
    end

    if (top10 == MOVI_TOP10 && instr[5] == 1'b1) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVI_IL;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.needs_imm16     = 1'b0;
      decoded.needs_imm32     = 1'b1;
      decoded.imm_sign_extend = 1'b0;
      decoded.alu_op          = ALU_OP_PASS_B;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
      decoded.wb_flag_mask    = '{n: 1'b1, c: 1'b0, z: 1'b1, v: 1'b1};
    end

    if (top6 == MOVK_TOP6) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVK;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.k5              = instr[9:5];
      decoded.needs_imm16     = 1'b0;
      decoded.needs_imm32     = 1'b0;
      decoded.imm_sign_extend = 1'b0;
      decoded.alu_op          = ALU_OP_PASS_B;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b0;
    end

    if (top6 == ADDK_TOP6) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_ADDK;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.k5              = instr[9:5];
      decoded.alu_op          = ALU_OP_ADD;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
    end

    if (top6 == SUBK_TOP6) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_SUBK;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.k5              = instr[9:5];
      decoded.alu_op          = ALU_OP_SUB;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
    end

    if (top11 == ADDI_IW_TOP11) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_ADDI_IW;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.needs_imm16     = 1'b1;
      decoded.imm_sign_extend = 1'b1;
      decoded.alu_op          = ALU_OP_ADD;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
    end

    if (top11 == SUBI_IW_TOP11) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_SUBI_IW;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.needs_imm16     = 1'b1;
      decoded.imm_sign_extend = 1'b1;
      decoded.alu_op          = ALU_OP_SUB;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
    end

    if (top11 == CMPI_IW_TOP11) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_CMPI_IW;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.needs_imm16     = 1'b1;
      decoded.imm_sign_extend = 1'b1;
      decoded.alu_op          = ALU_OP_CMP;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b1;
    end

    if (top11 == ADDI_IL_TOP11) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_ADDI_IL;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.needs_imm32 = 1'b1;
      decoded.alu_op      = ALU_OP_ADD;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
    end
    if (top11 == SUBI_IL_TOP11) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_SUBI_IL;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.needs_imm32 = 1'b1;
      decoded.alu_op      = ALU_OP_SUB;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
    end
    if (top11 == CMPI_IL_TOP11) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_CMPI_IL;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.needs_imm32 = 1'b1;
      decoded.alu_op      = ALU_OP_CMP;
      decoded.wb_reg_en   = 1'b0;
      decoded.wb_flags_en = 1'b1;
    end
    if (top11 == ANDI_IL_TOP11) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_ANDI_IL;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.needs_imm32 = 1'b1;

      decoded.alu_op      = ALU_OP_ANDN;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b0};
    end
    if (top11 == ORI_IL_TOP11) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_ORI_IL;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.needs_imm32 = 1'b1;
      decoded.alu_op      = ALU_OP_OR;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b0};
    end
    if (top11 == XORI_IL_TOP11) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_XORI_IL;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.needs_imm32 = 1'b1;
      decoded.alu_op      = ALU_OP_XOR;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b0};
    end

    if (top6 == MOVE_RR_TOP6) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_MOVE_RR;

      decoded.rs_file     = reg_file_from_instr;
      decoded.rd_file     = instr[9] ? reg_file_t'(~instr[4])
                                     : reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.rs_idx      = rs_idx_from_instr;
      decoded.alu_op      = ALU_OP_PASS_A;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;

      decoded.wb_flag_mask = '{n: 1'b1, c: 1'b0, z: 1'b1, v: 1'b1};
    end

    if (top7 == MOVX_TOP7) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_MOVX;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.rs_idx      = rs_idx_from_instr;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b0;
    end

    if (top7 == MOVY_TOP7) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_MOVY;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.rs_idx      = rs_idx_from_instr;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b0;
    end

    if (top7 == CVXYL_TOP7) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_CVXYL;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.rs_idx      = rs_idx_from_instr;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b0;
    end

    if (top7 == ADDXY_TOP7) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_ADDXY;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.rs_idx      = rs_idx_from_instr;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
    end

    if (top7 == SUBXY_TOP7) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_SUBXY;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.rs_idx      = rs_idx_from_instr;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
    end

    if (top7 == DRAV_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_DRAV;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.wb_reg_en       = 1'b1;
      decoded.needs_memory_op = 1'b1;
    end

    if ((instr[15:8] == 8'hDF) && (instr[6:0] == 7'h1A)) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_LINE;
      decoded.wb_reg_en       = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top7 == CMPXY_TOP7) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_CMPXY;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.rs_idx      = rs_idx_from_instr;
      decoded.wb_reg_en   = 1'b0;
      decoded.wb_flags_en = 1'b1;
    end

    if (top7 == MPYS_TOP7) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_MPYS;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.rs_idx       = rs_idx_from_instr;
      decoded.wb_reg_en    = 1'b1;
      decoded.wb_flags_en  = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b1, c: 1'b0, z: 1'b1, v: 1'b0};
    end

    if (top7 == MPYU_TOP7) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_MPYU;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.rs_idx       = rs_idx_from_instr;
      decoded.wb_reg_en    = 1'b1;
      decoded.wb_flags_en  = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b0};
    end

    if (top7 == DIVU_TOP7) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_DIVU;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.rs_idx       = rs_idx_from_instr;
      decoded.wb_reg_en    = 1'b1;
      decoded.wb_flags_en  = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b1};
    end

    if (top7 == MODU_TOP7) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_MODU;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.rs_idx       = rs_idx_from_instr;
      decoded.wb_reg_en    = 1'b1;
      decoded.wb_flags_en  = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b1};
    end

    if (top7 == DIVS_TOP7) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_DIVS;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.rs_idx       = rs_idx_from_instr;
      decoded.wb_reg_en    = 1'b1;
      decoded.wb_flags_en  = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b1, c: 1'b0, z: 1'b1, v: 1'b1};
    end

    if (top7 == MODS_TOP7) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_MODS;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.rs_idx       = rs_idx_from_instr;
      decoded.wb_reg_en    = 1'b1;
      decoded.wb_flags_en  = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b1};
    end

    if (top7 == CPW_TOP7) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_CPW;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.rs_idx       = rs_idx_from_instr;
      decoded.wb_reg_en    = 1'b1;
      decoded.wb_flags_en  = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b0, z: 1'b0, v: 1'b1};
    end

    if (top6 == MOVE_STORE_TOP6) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_FIELD_STORE;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top6 == MOVE_LOAD_TOP6) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_FIELD_LOAD;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;

      decoded.wb_flag_mask    = '{n: 1'b1, c: 1'b0, z: 1'b1, v: 1'b1};
      decoded.needs_memory_op = 1'b1;
    end

    if (top6 == MOVE_OFF_STORE_TOP6) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_OFF_STORE;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.needs_imm16     = 1'b1;
      decoded.imm_sign_extend = 1'b1;
      decoded.needs_memory_op = 1'b1;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
    end

    if (top6 == MOVE_OFF_LOAD_TOP6) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_OFF_LOAD;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.needs_imm16     = 1'b1;
      decoded.imm_sign_extend = 1'b1;
      decoded.needs_memory_op = 1'b1;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
      decoded.wb_flag_mask    = '{n: 1'b1, c: 1'b0, z: 1'b1, v: 1'b1};
    end

    if (top6 == MOVE_OFF_M2M_PI_TOP6) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_OFF_M2M_PI;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.needs_imm16     = 1'b1;
      decoded.imm_sign_extend = 1'b1;
      decoded.move_mode       = MV_ADDR_POSTINC;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top6 == MOVE_ABS_M2M_PI_TOP6 && instr[8:5] == 4'b0000) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_ABS_M2M_PI;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.needs_imm32     = 1'b1;
      decoded.move_mode       = MV_ADDR_POSTINC;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top6 == MOVE_M2M_TOP6) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_FIELD_M2M;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top6 == MOVE_M2M_POSTINC_TOP6 || top6 == MOVE_M2M_PREDEC_TOP6) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_FIELD_M2M;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.move_mode       = (top6 == MOVE_M2M_PREDEC_TOP6)
                              ? MV_ADDR_PREDEC : MV_ADDR_POSTINC;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top6 == MOVE_STORE_POSTINC_TOP6 || top6 == MOVE_STORE_PREDEC_TOP6) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_FIELD_STORE;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.move_mode       = (top6 == MOVE_STORE_PREDEC_TOP6)
                              ? MV_ADDR_PREDEC : MV_ADDR_POSTINC;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top6 == MOVE_LOAD_POSTINC_TOP6 || top6 == MOVE_LOAD_PREDEC_TOP6) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_FIELD_LOAD;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.move_mode       = (top6 == MOVE_LOAD_PREDEC_TOP6)
                              ? MV_ADDR_PREDEC : MV_ADDR_POSTINC;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
      decoded.wb_flag_mask    = '{n: 1'b1, c: 1'b0, z: 1'b1, v: 1'b1};
      decoded.needs_memory_op = 1'b1;
    end

    if (top6 == SLA_K_TOP6) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_SLA_K;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.k5          = instr[9:5];
      decoded.shift_op    = SHIFT_OP_SLA;
      decoded.use_shifter = 1'b1;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b1, c: 1'b1, z: 1'b1, v: 1'b1};
    end
    if (top6 == SLL_K_TOP6) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_SLL_K;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.k5          = instr[9:5];
      decoded.shift_op    = SHIFT_OP_SLL;
      decoded.use_shifter = 1'b1;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b1, z: 1'b1, v: 1'b0};
    end
    if (top6 == SRA_K_TOP6) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_SRA_K;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.k5          = (~instr[9:5]) + 5'd1;
      decoded.shift_op    = SHIFT_OP_SRA;
      decoded.use_shifter = 1'b1;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b1, c: 1'b1, z: 1'b1, v: 1'b0};
    end
    if (top6 == SRL_K_TOP6) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_SRL_K;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.k5          = (~instr[9:5]) + 5'd1;
      decoded.shift_op    = SHIFT_OP_SRL;
      decoded.use_shifter = 1'b1;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b1, z: 1'b1, v: 1'b0};
    end
    if (top6 == RL_K_TOP6) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_RL_K;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.k5          = instr[9:5];
      decoded.shift_op    = SHIFT_OP_RL;
      decoded.use_shifter = 1'b1;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b1, z: 1'b1, v: 1'b0};
    end

    if (instr[15:7] == UNARY_TOP9) begin
      case (instr[6:5])
        2'b00: begin
          decoded.illegal         = 1'b0;
          decoded.iclass          = INSTR_ABS;
          decoded.rd_file         = reg_file_from_instr;
          decoded.rd_idx          = reg_idx_from_instr;
          decoded.alu_op          = ALU_OP_ABS;
          decoded.wb_reg_en       = 1'b1;
          decoded.wb_flags_en     = 1'b1;
          decoded.wb_flag_mask    = '{n: 1'b1, c: 1'b0, z: 1'b1, v: 1'b1};
        end
        2'b01: begin
          decoded.illegal         = 1'b0;
          decoded.iclass          = INSTR_NEG;
          decoded.rd_file         = reg_file_from_instr;
          decoded.rd_idx          = reg_idx_from_instr;
          decoded.alu_op          = ALU_OP_NEG;
          decoded.wb_reg_en       = 1'b1;
          decoded.wb_flags_en     = 1'b1;
        end
        2'b10: begin
          decoded.illegal         = 1'b0;
          decoded.iclass          = INSTR_NEGB;
          decoded.rd_file         = reg_file_from_instr;
          decoded.rd_idx          = reg_idx_from_instr;
          decoded.alu_op          = ALU_OP_SUBB;
          decoded.wb_reg_en       = 1'b1;
          decoded.wb_flags_en     = 1'b1;
        end
        2'b11: begin
          decoded.illegal         = 1'b0;
          decoded.iclass          = INSTR_NOT;
          decoded.rd_file         = reg_file_from_instr;
          decoded.rd_idx          = reg_idx_from_instr;
          decoded.alu_op          = ALU_OP_NOT;
          decoded.wb_reg_en       = 1'b1;
          decoded.wb_flags_en     = 1'b1;
          decoded.wb_flag_mask    = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b0};
        end

        default: ;
      endcase
    end

    if (top7 == SLA_RR_TOP7) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_SLA_RR;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.rs_idx      = rs_idx_from_instr;
      decoded.shift_op    = SHIFT_OP_SLA;
      decoded.use_shifter = 1'b1;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b1, c: 1'b1, z: 1'b1, v: 1'b1};
    end
    if (top7 == SLL_RR_TOP7) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_SLL_RR;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.rs_idx      = rs_idx_from_instr;
      decoded.shift_op    = SHIFT_OP_SLL;
      decoded.use_shifter = 1'b1;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b1, z: 1'b1, v: 1'b0};
    end
    if (top7 == SRA_RR_TOP7) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_SRA_RR;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.rs_idx      = rs_idx_from_instr;
      decoded.shift_op    = SHIFT_OP_SRA;
      decoded.use_shifter = 1'b1;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b1, c: 1'b1, z: 1'b1, v: 1'b0};
    end
    if (top7 == SRL_RR_TOP7) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_SRL_RR;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.rs_idx      = rs_idx_from_instr;
      decoded.shift_op    = SHIFT_OP_SRL;
      decoded.use_shifter = 1'b1;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b1, z: 1'b1, v: 1'b0};
    end
    if (top7 == RL_RR_TOP7) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_RL_RR;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.rs_idx      = rs_idx_from_instr;
      decoded.shift_op    = SHIFT_OP_RL;
      decoded.use_shifter = 1'b1;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b1, z: 1'b1, v: 1'b0};
    end

    if (top7 == LMO_RR_TOP7) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_LMO_RR;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.rs_idx       = rs_idx_from_instr;
      decoded.wb_reg_en    = 1'b1;
      decoded.wb_flags_en  = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b0};
    end

    if (instr[15:10] == SETF_TOP6 && instr[8] && (instr[7:6] == 2'b01)) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_SETF;
      decoded.wb_reg_en    = 1'b0;
      decoded.wb_flags_en  = 1'b0;
    end

    if (instr[15:10] == SETF_TOP6 && instr[8] && (instr[7:5] == 3'b000)) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_SEXT;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.wb_reg_en    = 1'b1;
      decoded.wb_flags_en  = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b1, c: 1'b0, z: 1'b1, v: 1'b0};
    end
    if (instr[15:10] == SETF_TOP6 && instr[8] && (instr[7:5] == 3'b001)) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_ZEXT;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.wb_reg_en    = 1'b1;
      decoded.wb_flags_en  = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b0};
    end

    if (instr[15:10] == SETF_TOP6 && instr[8] && (instr[7:5] == 3'b100)) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_ABS_STORE;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rs_idx          = reg_idx_from_instr;
      decoded.needs_imm32     = 1'b1;
      decoded.needs_memory_op = 1'b1;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
    end

    if (instr[15:10] == SETF_TOP6 && instr[8] && (instr[7:5] == 3'b101)) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_ABS_LOAD;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.needs_imm32     = 1'b1;
      decoded.needs_memory_op = 1'b1;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
      decoded.wb_flag_mask    = '{n: 1'b1, c: 1'b0, z: 1'b1, v: 1'b1};
    end

    if (top7 == MOVB_STORE_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_FIELD_STORE;
      decoded.force_byte      = 1'b1;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top7 == MOVB_LOAD_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_FIELD_LOAD;
      decoded.force_byte      = 1'b1;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
      decoded.wb_flag_mask    = '{n: 1'b1, c: 1'b0, z: 1'b1, v: 1'b1};
      decoded.needs_memory_op = 1'b1;
    end

    if (top7 == MOVB_M2M_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_FIELD_M2M;
      decoded.force_byte      = 1'b1;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top7 == MOVB_OFF_STORE_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_OFF_STORE;
      decoded.force_byte      = 1'b1;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.needs_imm16     = 1'b1;
      decoded.imm_sign_extend = 1'b1;
      decoded.needs_memory_op = 1'b1;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
    end

    if (top7 == MOVB_OFF_LOAD_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_OFF_LOAD;
      decoded.force_byte      = 1'b1;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.needs_imm16     = 1'b1;
      decoded.imm_sign_extend = 1'b1;
      decoded.needs_memory_op = 1'b1;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
      decoded.wb_flag_mask    = '{n: 1'b1, c: 1'b0, z: 1'b1, v: 1'b1};
    end

    if (top7 == MOVB_OFF_M2M_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVB_OFF_M2M;
      decoded.force_byte      = 1'b1;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.needs_imm32     = 1'b1;
      decoded.needs_memory_op = 1'b1;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
    end

    if (top6 == MOVE_OFF_M2M_TOP6) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_OFF_M2M;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.needs_imm32     = 1'b1;
      decoded.needs_memory_op = 1'b1;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
    end

    if (instr == MOVB_ABS_M2M_OPCODE) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVB_ABS_M2M;
      decoded.force_byte      = 1'b1;
      decoded.needs_imm64     = 1'b1;
      decoded.needs_memory_op = 1'b1;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
    end

    if ((instr & MOVE_ABS_M2M_MASK) == MOVE_ABS_M2M_OPCODE) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_ABS_M2M;
      decoded.needs_imm64     = 1'b1;
      decoded.needs_memory_op = 1'b1;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
    end

    if (instr[15:10] == SETF_TOP6 && !instr[9] && instr[8] && (instr[7:5] == 3'b111)) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_ABS_STORE;
      decoded.force_byte      = 1'b1;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rs_idx          = reg_idx_from_instr;
      decoded.needs_imm32     = 1'b1;
      decoded.needs_memory_op = 1'b1;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
    end

    if (instr[15:10] == SETF_TOP6 && instr[9] && instr[8] && (instr[7:5] == 3'b111)) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_ABS_LOAD;
      decoded.force_byte      = 1'b1;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.needs_imm32     = 1'b1;
      decoded.needs_memory_op = 1'b1;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
      decoded.wb_flag_mask    = '{n: 1'b1, c: 1'b0, z: 1'b1, v: 1'b1};
    end

    if (top7 == PIXT_STORE_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_FIELD_STORE;
      decoded.force_pixel     = 1'b1;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top7 == PIXT_LOAD_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_FIELD_LOAD;
      decoded.force_pixel     = 1'b1;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;

      decoded.wb_flag_mask    = '{n: 1'b0, c: 1'b0, z: 1'b0, v: 1'b1};
      decoded.needs_memory_op = 1'b1;
    end

    if (top7 == PIXT_M2M_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_FIELD_M2M;
      decoded.force_pixel     = 1'b1;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top7 == PIXT_XY_STORE_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_FIELD_STORE;
      decoded.force_pixel     = 1'b1;
      decoded.xy_addr         = 1'b1;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top7 == PIXT_XY_LOAD_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_FIELD_LOAD;
      decoded.force_pixel     = 1'b1;
      decoded.xy_addr         = 1'b1;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
      decoded.wb_flag_mask    = '{n: 1'b0, c: 1'b0, z: 1'b0, v: 1'b1};
      decoded.needs_memory_op = 1'b1;
    end

    if (top7 == PIXT_XY_M2M_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MOVE_FIELD_M2M;
      decoded.force_pixel     = 1'b1;
      decoded.xy_addr         = 1'b1;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (instr[15:10] == EXGF_TOP6 && instr[8] && (instr[7:5] == 3'b000)) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_EXGF;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.wb_reg_en    = 1'b1;
      decoded.wb_flags_en  = 1'b0;
    end

    if (instr == DINT_OPCODE) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_DINT;
      decoded.wb_reg_en   = 1'b0;
      decoded.wb_flags_en = 1'b0;
    end
    if (instr == EINT_OPCODE) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_EINT;
      decoded.wb_reg_en   = 1'b0;
      decoded.wb_flags_en = 1'b0;
    end

    if (instr == PUSHST_OPCODE) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_PUSHST;
      decoded.rd_file         = REG_FILE_A;
      decoded.rd_idx          = REG_SP_IDX;
      decoded.rs_idx          = REG_SP_IDX;
      decoded.alu_op          = ALU_OP_SUB;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (instr == POPST_OPCODE) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_POPST;
      decoded.rd_file         = REG_FILE_A;
      decoded.rd_idx          = REG_SP_IDX;
      decoded.rs_idx          = REG_SP_IDX;
      decoded.alu_op          = ALU_OP_ADD;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top11 == CALL_RS_TOP11) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_CALL_RS;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = REG_SP_IDX;
      decoded.rs_idx          = reg_idx_from_instr;
      decoded.alu_op          = ALU_OP_SUB;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top11 == RETS_TOP11) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_RETS;
      decoded.rd_file         = REG_FILE_A;
      decoded.rd_idx          = REG_SP_IDX;
      decoded.rs_idx          = REG_SP_IDX;
      decoded.k5              = instr[4:0];
      decoded.alu_op          = ALU_OP_ADD;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (instr == CALLA_OPCODE) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_CALLA;
      decoded.rd_file         = REG_FILE_A;
      decoded.rd_idx          = REG_SP_IDX;
      decoded.alu_op          = ALU_OP_SUB;
      decoded.needs_imm32     = 1'b1;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (instr == CALLR_OPCODE) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_CALLR;
      decoded.rd_file         = REG_FILE_A;
      decoded.rd_idx          = REG_SP_IDX;
      decoded.alu_op          = ALU_OP_SUB;
      decoded.needs_imm16     = 1'b1;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (instr == RETI_OPCODE) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_RETI;
      decoded.rd_file         = REG_FILE_A;
      decoded.rd_idx          = REG_SP_IDX;
      decoded.rs_idx          = REG_SP_IDX;
      decoded.alu_op          = ALU_OP_ADD;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top11 == TRAP_TOP11) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_TRAP;
      decoded.rd_file         = REG_FILE_A;
      decoded.rd_idx          = REG_SP_IDX;
      decoded.rs_idx          = REG_SP_IDX;
      decoded.k5              = instr[4:0];
      decoded.alu_op          = ALU_OP_SUB;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b1;
    end

    if (top11 == MMTM_TOP11) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MMTM;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = reg_idx_from_instr;
      decoded.alu_op          = ALU_OP_SUB;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
      decoded.wb_flag_mask    = '{n: 1'b1, c: 1'b0, z: 1'b0, v: 1'b0};
      decoded.needs_imm16     = 1'b1;
      decoded.needs_memory_op = 1'b1;
    end

    if (top11 == MMFM_TOP11) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_MMFM;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = reg_idx_from_instr;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_imm16     = 1'b1;
      decoded.needs_memory_op = 1'b1;
    end

    if (top7 == ADD_RR_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_ADD_RR;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.alu_op          = ALU_OP_ADD;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
    end

    if (top7 == ADDC_RR_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_ADDC_RR;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.alu_op          = ALU_OP_ADDC;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
    end

    if (top7 == SUB_RR_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_SUB_RR;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;

      decoded.alu_op          = ALU_OP_SUB;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
    end

    if (top7 == SUBB_RR_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_SUBB_RR;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.alu_op          = ALU_OP_SUBB;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
    end

    if (top7 == AND_RR_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_AND_RR;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.alu_op          = ALU_OP_AND;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
      decoded.wb_flag_mask    = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b0};
    end

    if (top7 == ANDN_RR_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_ANDN_RR;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;

      decoded.alu_op          = ALU_OP_ANDN;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
      decoded.wb_flag_mask    = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b0};
    end

    if (top7 == OR_RR_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_OR_RR;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.alu_op          = ALU_OP_OR;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
      decoded.wb_flag_mask    = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b0};
    end

    if (top7 == XOR_RR_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_XOR_RR;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.alu_op          = ALU_OP_XOR;
      decoded.wb_reg_en       = 1'b1;
      decoded.wb_flags_en     = 1'b1;
      decoded.wb_flag_mask    = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b0};
    end

    if (top7 == CMP_RR_TOP7) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_CMP_RR;
      decoded.rd_file         = reg_file_from_instr;
      decoded.rd_idx          = reg_idx_from_instr;
      decoded.rs_idx          = rs_idx_from_instr;
      decoded.alu_op          = ALU_OP_CMP;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b1;
    end

    if (instr[15:12] == JRCC_TOP4 &&
        instr[7:0] != 8'h00 && instr[7:0] != 8'h80 &&
        (instr[11:8] == CC_UC ||
         instr[11:8] == CC_LO ||
         instr[11:8] == CC_LS ||
         instr[11:8] == CC_HI ||
         instr[11:8] == CC_LT ||
         instr[11:8] == CC_LE ||
         instr[11:8] == CC_GT ||
         instr[11:8] == CC_GE ||
         instr[11:8] == CC_EQ ||
         instr[11:8] == CC_NE ||
         instr[11:8] == CC_HS ||
         instr[11:8] == CC_C  ||
         instr[11:8] == CC_V  ||
         instr[11:8] == CC_NV ||
         instr[11:8] == CC_N  ||
         instr[11:8] == CC_NN)) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_JRCC_SHORT;
      decoded.branch_cc   = instr[11:8];
      decoded.wb_reg_en   = 1'b0;
      decoded.wb_flags_en = 1'b0;
    end

    if (instr[15:12] == JRCC_TOP4 &&
        instr[7:0] == 8'h00 &&
        (instr[11:8] == CC_UC ||
         instr[11:8] == CC_LO ||
         instr[11:8] == CC_LS ||
         instr[11:8] == CC_HI ||
         instr[11:8] == CC_LT ||
         instr[11:8] == CC_LE ||
         instr[11:8] == CC_GT ||
         instr[11:8] == CC_GE ||
         instr[11:8] == CC_EQ ||
         instr[11:8] == CC_NE ||
         instr[11:8] == CC_HS ||
         instr[11:8] == CC_C  ||
         instr[11:8] == CC_V  ||
         instr[11:8] == CC_NV ||
         instr[11:8] == CC_N  ||
         instr[11:8] == CC_NN)) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_JRCC_LONG;
      decoded.branch_cc   = instr[11:8];
      decoded.needs_imm16 = 1'b1;
      decoded.wb_reg_en   = 1'b0;
      decoded.wb_flags_en = 1'b0;
    end

    if (instr == NOP_OPCODE) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_NOP;
      decoded.wb_reg_en   = 1'b0;
      decoded.wb_flags_en = 1'b0;
    end

    if (instr == EMU_OPCODE) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_EMU;
      decoded.wb_reg_en   = 1'b0;
      decoded.wb_flags_en = 1'b0;
    end

    if (instr == 16'h0FC0) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_FILL_L;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b0;
    end

    if (instr == 16'h0FE0) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_FILL_XY;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b0;
    end

    if (instr == 16'h0F00) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_PIXBLT_LL;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b0;
    end

    if (instr == 16'h0F20) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_PIXBLT_LL;
      decoded.blt_dst_xy      = 1'b1;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b0;
    end
    if (instr == 16'h0F40) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_PIXBLT_LL;
      decoded.blt_src_xy      = 1'b1;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b0;
    end
    if (instr == 16'h0F60) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_PIXBLT_LL;
      decoded.blt_src_xy      = 1'b1;
      decoded.blt_dst_xy      = 1'b1;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b0;
    end

    if (instr == 16'h0F80) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_PIXBLT_LL;
      decoded.blt_binary      = 1'b1;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b0;
    end
    if (instr == 16'h0FA0) begin
      decoded.illegal         = 1'b0;
      decoded.iclass          = INSTR_PIXBLT_LL;
      decoded.blt_binary      = 1'b1;
      decoded.blt_dst_xy      = 1'b1;
      decoded.wb_reg_en       = 1'b0;
      decoded.wb_flags_en     = 1'b0;
      decoded.needs_memory_op = 1'b0;
    end

    if (top11 == JUMP_RS_TOP11) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_JUMP_RS;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rs_idx      = reg_idx_from_instr;
      decoded.wb_reg_en   = 1'b0;
      decoded.wb_flags_en = 1'b0;
    end

    if (top11 == DSJ_TOP11 || top11 == DSJEQ_TOP11 || top11 == DSJNE_TOP11) begin
      decoded.illegal     = 1'b0;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.k5          = 5'd1;
      decoded.alu_op      = ALU_OP_SUB;
      decoded.needs_imm16 = 1'b1;
      decoded.imm_sign_extend = 1'b0;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b0;
      unique case (top11)
        DSJ_TOP11:   decoded.iclass = INSTR_DSJ;
        DSJEQ_TOP11: decoded.iclass = INSTR_DSJEQ;
        DSJNE_TOP11: decoded.iclass = INSTR_DSJNE;
        default:     decoded.iclass = INSTR_ILLEGAL;
      endcase
    end

    if (instr[15:12] == JRCC_TOP4 &&
        instr[7:0] == 8'h80 &&
        (instr[11:8] == CC_UC ||
         instr[11:8] == CC_LO ||
         instr[11:8] == CC_LS ||
         instr[11:8] == CC_HI ||
         instr[11:8] == CC_LT ||
         instr[11:8] == CC_LE ||
         instr[11:8] == CC_GT ||
         instr[11:8] == CC_GE ||
         instr[11:8] == CC_EQ ||
         instr[11:8] == CC_NE ||
         instr[11:8] == CC_HS ||
         instr[11:8] == CC_C  ||
         instr[11:8] == CC_V  ||
         instr[11:8] == CC_NV ||
         instr[11:8] == CC_N  ||
         instr[11:8] == CC_NN)) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_JACC;
      decoded.branch_cc   = instr[11:8];
      decoded.needs_imm32 = 1'b1;
      decoded.wb_reg_en   = 1'b0;
      decoded.wb_flags_en = 1'b0;
    end

    if (instr[15:11] == DSJS_TOP5) begin
      decoded.illegal     = 1'b0;
      decoded.iclass      = INSTR_DSJS;
      decoded.rd_file     = reg_file_from_instr;
      decoded.rd_idx      = reg_idx_from_instr;
      decoded.k5          = 5'd1;
      decoded.alu_op      = ALU_OP_SUB;
      decoded.wb_reg_en   = 1'b1;
      decoded.wb_flags_en = 1'b0;
    end

    if (top6 == BTST_K_TOP6) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_BTST_K;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;

      decoded.k5           = ~instr[9:5];
      decoded.alu_op       = ALU_OP_AND;
      decoded.wb_reg_en    = 1'b0;
      decoded.wb_flags_en  = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b0};
    end

    if (instr == CLRC_OPCODE) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_CLRC;
      decoded.wb_reg_en    = 1'b0;
      decoded.wb_flags_en  = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b1, z: 1'b0, v: 1'b0};
    end

    if (instr == SETC_OPCODE) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_SETC;
      decoded.wb_reg_en    = 1'b0;
      decoded.wb_flags_en  = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b1, z: 1'b0, v: 1'b0};
    end

    if (top11 == GETST_TOP11) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_GETST;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.wb_reg_en    = 1'b1;
      decoded.wb_flags_en  = 1'b0;
    end

    if (top11 == PUTST_TOP11) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_PUTST;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rs_idx       = reg_idx_from_instr;
      decoded.wb_reg_en    = 1'b0;
      decoded.wb_flags_en  = 1'b0;
    end

    if (top11 == GETPC_TOP11) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_GETPC;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.wb_reg_en    = 1'b1;
      decoded.wb_flags_en  = 1'b0;
    end

    if (top11 == EXGPC_TOP11) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_EXGPC;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.wb_reg_en    = 1'b1;
      decoded.wb_flags_en  = 1'b0;
    end

    if (top11 == REV_TOP11) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_REV;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.wb_reg_en    = 1'b1;
      decoded.wb_flags_en  = 1'b0;
    end

    if (top7 == BTST_RR_TOP7) begin
      decoded.illegal      = 1'b0;
      decoded.iclass       = INSTR_BTST_RR;
      decoded.rd_file      = reg_file_from_instr;
      decoded.rd_idx       = reg_idx_from_instr;
      decoded.rs_idx       = rs_idx_from_instr;
      decoded.alu_op       = ALU_OP_AND;
      decoded.wb_reg_en    = 1'b0;
      decoded.wb_flags_en  = 1'b1;
      decoded.wb_flag_mask = '{n: 1'b0, c: 1'b0, z: 1'b1, v: 1'b0};
    end
  end

endmodule : tms34010_decode
`default_nettype wire
