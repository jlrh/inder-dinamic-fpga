`default_nettype none
package tms34010_pkg;

  parameter int unsigned ADDR_WIDTH       = 32;
  parameter int unsigned DATA_WIDTH       = 32;

  parameter int unsigned FIELD_SIZE_WIDTH = 6;

  parameter int unsigned LOCAL_WORD_WIDTH     = 16;
  parameter int unsigned LOCAL_WORD_ADDR_LSB  = 4;
  parameter int unsigned FIELD_WINDOW_WIDTH   = 3 * LOCAL_WORD_WIDTH;
  parameter int unsigned FIELD_MAX_WORDS      = 3;
  typedef logic [LOCAL_WORD_WIDTH-1:0] local_word_t;

  typedef enum logic [3:0] {
    LOCAL_CYCLE_WORD_READ      = 4'd0,
    LOCAL_CYCLE_WORD_WRITE     = 4'd1,
    LOCAL_CYCLE_SCREEN_REFRESH = 4'd2,
    LOCAL_CYCLE_DRAM_RAS       = 4'd3,
    LOCAL_CYCLE_DRAM_CBR       = 4'd4,
    LOCAL_CYCLE_IO_READ        = 4'd5,
    LOCAL_CYCLE_IO_WRITE       = 4'd6,
    LOCAL_CYCLE_PIXEL_MTR      = 4'd7,
    LOCAL_CYCLE_PIXEL_RTM      = 4'd8
  } local_cycle_kind_t;

  typedef enum logic [2:0] {
    LOCAL_PHASE_Q1A = 3'd0,
    LOCAL_PHASE_Q1B = 3'd1,
    LOCAL_PHASE_Q2A = 3'd2,
    LOCAL_PHASE_Q2B = 3'd3,
    LOCAL_PHASE_Q3A = 3'd4,
    LOCAL_PHASE_Q3B = 3'd5,
    LOCAL_PHASE_Q4A = 3'd6,
    LOCAL_PHASE_Q4B = 3'd7
  } local_subphase_t;

  typedef struct packed {
    local_cycle_kind_t             kind;
    logic [ADDR_WIDTH-1:0]         addr;
    local_word_t                   wdata;
    local_word_t                   io_rdata;
    logic                          iaq;
    logic [13:0]                   srfaddr;
    logic [15:0]                   dpytap;
    logic                          screen_org;
    logic [7:0]                    dram_row;
  } local_cycle_cmd_t;

  parameter logic [FIELD_SIZE_WIDTH-1:0] INSTR_WORD_BITS = 6'd16;

  parameter int unsigned PC_ADVANCE_WIDTH = 8;

  parameter logic [ADDR_WIDTH-1:0] RESET_PC = '0;

  typedef enum logic [5:0] {
    CORE_RESET        = 6'd0,
    CORE_FETCH        = 6'd1,
    CORE_DECODE       = 6'd2,
    CORE_FETCH_IMM_LO = 6'd3,
    CORE_FETCH_IMM_HI = 6'd4,
    CORE_EXECUTE      = 6'd5,
    CORE_MEMORY       = 6'd6,
    CORE_WRITEBACK    = 6'd7,
    CORE_DIVIDE       = 6'd8,
    CORE_FILL_SETUP   = 6'd9,

    CORE_FILL         = 6'd10,
    CORE_FILL_WB      = 6'd11,
    CORE_PBLT_SETUP   = 6'd12,
    CORE_PBLT         = 6'd13,
    CORE_PBLT_WB      = 6'd14,
    CORE_PBLT_WB2     = 6'd15,
    CORE_PBLT_SETUP2  = 6'd16,
    CORE_INT_PUSH_ST  = 6'd17,
    CORE_INT_PUSH_PC  = 6'd18,
    CORE_INT_VECTOR   = 6'd19,
    CORE_INT_DONE     = 6'd20,
    CORE_FILL_SETUP_WIN = 6'd21,
    CORE_PBLT_SETUP_WIN = 6'd22,
    CORE_FILL_WIN_MISS  = 6'd23,
    CORE_PBLT_WIN_MISS  = 6'd24,
    CORE_FILL_WIN_HIT   = 6'd25,
    CORE_PBLT_WIN_HIT   = 6'd26,
    CORE_DRAV           = 6'd27,
    CORE_DRAV_SETUP_WIN = 6'd28,
    CORE_LINE_SETUP1    = 6'd29,
    CORE_LINE_SETUP2    = 6'd30,
    CORE_LINE_SETUP3    = 6'd31,
    CORE_LINE_DRAW      = 6'd32,
    CORE_LINE_WB_D      = 6'd33,
    CORE_LINE_WB_DADDR  = 6'd34,
    CORE_LINE_WB_COUNT  = 6'd35,
    CORE_LINE_SETUP_WIN = 6'd36,
    CORE_PIXT_SETUP_WIN = 6'd37,
    CORE_FETCH_IMM_EXT_LO = 6'd38,
    CORE_FETCH_IMM_EXT_HI = 6'd39,
    CORE_EMU_HALT         = 6'd40,
    CORE_RESET_HALT       = 6'd41,
    CORE_HOST_HALT        = 6'd42,
    CORE_DECODE_WAIT      = 6'd43,
    CORE_DISPATCH         = 6'd44,
    CORE_FILL_W1_DYDX     = 6'd45,
    CORE_PBLT_W1_DYDX     = 6'd46,
    CORE_ARRAY_CKPT_B0    = 6'd47,
    CORE_ARRAY_CKPT_B2    = 6'd48,
    CORE_ARRAY_CKPT_B10   = 6'd49,
    CORE_ARRAY_CKPT_B11   = 6'd50,
    CORE_ARRAY_CKPT_B12   = 6'd51,
    CORE_ARRAY_CKPT_B13   = 6'd52,
    CORE_ARRAY_CKPT_B14   = 6'd53,
    CORE_ARRAY_RESUME1    = 6'd54,
    CORE_ARRAY_RESUME2    = 6'd55,
    CORE_ARRAY_RESUME3    = 6'd56,
    CORE_ARRAY_RESUME4    = 6'd57,
    CORE_LINE_CKPT_D      = 6'd58,
    CORE_LINE_CKPT_DADDR  = 6'd59,
    CORE_LINE_CKPT_COUNT  = 6'd60,
    CORE_PBLT_WIN_EVAL    = 6'd61,
    CORE_PBLT_WIN_OFFSETS = 6'd62,
    CORE_PBLT_WIN_APPLY   = 6'd63
  } core_state_t;

  typedef enum logic {
    REG_FILE_A = 1'b0,
    REG_FILE_B = 1'b1
  } reg_file_t;

  typedef logic [3:0] reg_idx_t;

  parameter reg_idx_t REG_SP_IDX = 4'hF;

  parameter reg_idx_t CPW_WSTART_IDX = 4'd5;
  parameter reg_idx_t CPW_WEND_IDX   = 4'd6;

  parameter reg_idx_t B_SADDR_IDX  = 4'd0;
  parameter reg_idx_t B_SPTCH_IDX  = 4'd1;
  parameter reg_idx_t B_DADDR_IDX  = 4'd2;
  parameter reg_idx_t B_DPTCH_IDX  = 4'd3;
  parameter reg_idx_t B_OFFSET_IDX = 4'd4;
  parameter reg_idx_t B_DYDX_IDX   = 4'd7;
  parameter reg_idx_t B_COLOR0_IDX = 4'd8;
  parameter reg_idx_t B_COLOR1_IDX = 4'd9;

  parameter reg_idx_t B_COUNT_IDX  = 4'd10;
  parameter reg_idx_t B_INC1_IDX   = 4'd11;
  parameter reg_idx_t B_INC2_IDX   = 4'd12;

  typedef enum logic [3:0] {
    ALU_OP_ADD    = 4'd0,
    ALU_OP_ADDC   = 4'd1,
    ALU_OP_SUB    = 4'd2,
    ALU_OP_SUBB   = 4'd3,
    ALU_OP_CMP    = 4'd4,
    ALU_OP_AND    = 4'd5,
    ALU_OP_ANDN   = 4'd6,
    ALU_OP_OR     = 4'd7,
    ALU_OP_XOR    = 4'd8,
    ALU_OP_NOT    = 4'd9,
    ALU_OP_NEG    = 4'd10,
    ALU_OP_PASS_A = 4'd11,
    ALU_OP_PASS_B = 4'd12,
    ALU_OP_ABS    = 4'd13

  } alu_op_t;

  typedef struct packed {
    logic n;
    logic c;
    logic z;
    logic v;
  } alu_flags_t;

  typedef enum logic [2:0] {
    SHIFT_OP_SLL = 3'd0,
    SHIFT_OP_SLA = 3'd1,
    SHIFT_OP_SRL = 3'd2,
    SHIFT_OP_SRA = 3'd3,
    SHIFT_OP_RL  = 3'd4,
    SHIFT_OP_RR  = 3'd5
  } shift_op_t;

  parameter int unsigned SHIFT_AMOUNT_WIDTH = 5;

  parameter int unsigned ST_FS0_LO  = 0;
  parameter int unsigned ST_FS0_HI  = 4;
  parameter int unsigned ST_FE0_BIT = 5;
  parameter int unsigned ST_FS1_LO  = 6;
  parameter int unsigned ST_FS1_HI  = 10;
  parameter int unsigned ST_FE1_BIT = 11;
  parameter int unsigned ST_IE_BIT  = 21;
  parameter int unsigned ST_PBX_BIT = 25;
  parameter int unsigned ST_V_BIT   = 28;
  parameter int unsigned ST_Z_BIT   = 29;
  parameter int unsigned ST_C_BIT   = 30;
  parameter int unsigned ST_N_BIT   = 31;
  parameter logic [DATA_WIDTH-1:0] ST_RESET_VALUE = 32'h0000_0010;

  parameter logic [DATA_WIDTH-1:0] REV_VALUE = 32'h0000_0008;

  parameter logic [DATA_WIDTH-1:0] K_ZERO_VALUE = DATA_WIDTH'(32);

  parameter logic [DATA_WIDTH-1:0] TRAP_VECTOR_BASE = 32'hFFFF_FFE0;

  parameter logic [ADDR_WIDTH-1:0] RESET_VECTOR_ADDR = TRAP_VECTOR_BASE;

  parameter logic [ADDR_WIDTH-1:0] WORD_BIT_SIZE   = ADDR_WIDTH'(DATA_WIDTH);
  parameter logic [ADDR_WIDTH-1:0] WORD_BIT_SIZE_2 = ADDR_WIDTH'(2 * DATA_WIDTH);

  parameter logic [FIELD_SIZE_WIDTH-1:0] MEM_SIZE_32 = FIELD_SIZE_WIDTH'(DATA_WIDTH);

  parameter logic [ADDR_WIDTH-1:0] IO_BASE_ADDR  = 32'hC000_0000;
  parameter int unsigned           IO_REG_COUNT  = 32;
  parameter int unsigned           IO_REG_IDX_W  = 5;

  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_HESYNC  = 5'h00;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_HEBLNK  = 5'h01;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_HSBLNK  = 5'h02;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_HTOTAL  = 5'h03;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_VESYNC  = 5'h04;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_VEBLNK  = 5'h05;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_VSBLNK  = 5'h06;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_VTOTAL  = 5'h07;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_DPYCTL  = 5'h08;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_DPYSTRT = 5'h09;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_DPYINT  = 5'h0A;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_CONTROL = 5'h0B;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_HSTDATA = 5'h0C;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_HSTADRL = 5'h0D;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_HSTADRH = 5'h0E;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_HSTCTLL = 5'h0F;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_HSTCTLH = 5'h10;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_INTENB  = 5'h11;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_INTPEND = 5'h12;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_CONVSP  = 5'h13;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_CONVDP  = 5'h14;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_PSIZE   = 5'h15;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_PMASK   = 5'h16;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_RESERVED_17 = 5'h17;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_RESERVED_18 = 5'h18;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_RESERVED_19 = 5'h19;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_RESERVED_1A = 5'h1A;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_DPYTAP  = 5'h1B;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_HCOUNT  = 5'h1C;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_VCOUNT  = 5'h1D;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_DPYADR  = 5'h1E;
  parameter logic [IO_REG_IDX_W-1:0] IO_IDX_REFCNT  = 5'h1F;

  typedef enum logic [1:0] {
    HOST_REG_HSTADRL = 2'b00,
    HOST_REG_HSTADRH = 2'b01,
    HOST_REG_HSTDATA = 2'b10,
    HOST_REG_HSTCTL  = 2'b11
  } host_reg_sel_t;

  parameter int unsigned DPYCTL_HSD_BIT    = 0;
  parameter int unsigned DPYCTL_DUDATE_LO = 2;
  parameter int unsigned DPYCTL_DUDATE_HI = 9;
  parameter int unsigned DPYCTL_ORG_BIT    = 10;
  parameter int unsigned DPYCTL_SRT_BIT    = 11;
  parameter int unsigned DPYCTL_SRE_BIT    = 12;
  parameter int unsigned DPYCTL_DXV_BIT    = 13;
  parameter int unsigned DPYCTL_NIL_BIT    = 14;
  parameter int unsigned DPYCTL_ENV_BIT    = 15;
  parameter logic [15:0] DPYCTL_WRITABLE_MASK = 16'hFFFD;

  parameter int unsigned DPY_LNCNT_LO  = 0;
  parameter int unsigned DPY_LNCNT_HI  = 1;
  parameter int unsigned DPY_SRFADR_LO = 2;
  parameter int unsigned DPY_SRFADR_HI = 15;
  parameter int unsigned DPYTAP_LO      = 0;
  parameter int unsigned DPYTAP_HI      = 13;
  parameter logic [15:0] DPYTAP_MASK    = 16'h3FFF;

  parameter int unsigned INT_X1_BIT = 1;
  parameter int unsigned INT_X2_BIT = 2;
  parameter int unsigned INT_HI_BIT = 9;
  parameter int unsigned INT_DI_BIT = 10;
  parameter int unsigned INT_WV_BIT = 11;
  parameter logic [15:0] INT_SOURCE_MASK =
      (16'h0001 << INT_X1_BIT)
    | (16'h0001 << INT_X2_BIT)
    | (16'h0001 << INT_HI_BIT)
    | (16'h0001 << INT_DI_BIT)
    | (16'h0001 << INT_WV_BIT);
  parameter logic [ADDR_WIDTH-1:0] INT_VEC_X1 = 32'hFFFF_FFC0;
  parameter logic [ADDR_WIDTH-1:0] INT_VEC_X2 = 32'hFFFF_FFA0;
  parameter logic [ADDR_WIDTH-1:0] INT_VEC_HI = 32'hFFFF_FEC0;
  parameter logic [ADDR_WIDTH-1:0] INT_VEC_DI = 32'hFFFF_FEA0;
  parameter logic [ADDR_WIDTH-1:0] INT_VEC_WV = 32'hFFFF_FE80;
  parameter logic [ADDR_WIDTH-1:0] INT_VEC_ILLOP = 32'hFFFF_FC20;

  parameter logic [ADDR_WIDTH-1:0] INT_VEC_NMI   = 32'hFFFF_FEE0;
  parameter int unsigned           HSTCTL_NMI_BIT  = 8;
  parameter int unsigned           HSTCTL_NMIM_BIT = 9;
  parameter int unsigned           HSTCTL_INCW_BIT = 11;
  parameter int unsigned           HSTCTL_INCR_BIT = 12;
  parameter int unsigned           HSTCTL_LBL_BIT  = 13;
  parameter int unsigned           HSTCTL_CF_BIT   = 14;
  parameter int unsigned           HSTCTL_HLT_BIT  = 15;
  parameter int unsigned           HSTCTL_INTIN_BIT  = 3;
  parameter int unsigned           HSTCTL_INTOUT_BIT = 7;
  parameter logic [15:0] HSTCTLH_WRITABLE_MASK =
      (16'h0001 << HSTCTL_NMI_BIT)
    | (16'h0001 << HSTCTL_NMIM_BIT)
    | (16'h0001 << HSTCTL_INCW_BIT)
    | (16'h0001 << HSTCTL_INCR_BIT)
    | (16'h0001 << HSTCTL_LBL_BIT)
    | (16'h0001 << HSTCTL_CF_BIT)
    | (16'h0001 << HSTCTL_HLT_BIT);

  parameter int unsigned CTRL_RM_BIT   = 2;
  parameter int unsigned CTRL_RR_LO    = 3;
  parameter int unsigned CTRL_RR_HI    = 4;
  parameter int unsigned CTRL_T_BIT    = 5;
  parameter int unsigned CTRL_W_LO     = 6;
  parameter int unsigned CTRL_W_HI     = 7;
  parameter int unsigned CTRL_PBH_BIT  = 8;
  parameter int unsigned CTRL_PBV_BIT  = 9;
  parameter int unsigned CTRL_PPOP_LO  = 10;
  parameter int unsigned CTRL_PPOP_HI  = 14;
  parameter logic [15:0] CONTROL_WRITABLE_MASK = 16'hFFFC;

  parameter int unsigned INSTR_WORD_WIDTH = 16;
  typedef logic [INSTR_WORD_WIDTH-1:0] instr_word_t;

  typedef enum logic [6:0] {
    INSTR_ILLEGAL    = 7'd0,
    INSTR_MOVI_IW    = 7'd1,
    INSTR_MOVI_IL    = 7'd2,
    INSTR_MOVK       = 7'd3,
    INSTR_ADD_RR     = 7'd4,
    INSTR_SUB_RR     = 7'd5,
    INSTR_AND_RR     = 7'd6,
    INSTR_ANDN_RR    = 7'd7,
    INSTR_OR_RR      = 7'd8,
    INSTR_XOR_RR     = 7'd9,
    INSTR_CMP_RR     = 7'd10,
    INSTR_JRCC_SHORT = 7'd11,

    INSTR_ADDK       = 7'd12,
    INSTR_SUBK       = 7'd13,
    INSTR_NEG        = 7'd14,
    INSTR_NOT        = 7'd15,
    INSTR_ADDI_IW    = 7'd16,
    INSTR_SUBI_IW    = 7'd17,
    INSTR_CMPI_IW    = 7'd18,
    INSTR_SLA_K      = 7'd19,
    INSTR_SLL_K      = 7'd20,
    INSTR_SRA_K      = 7'd21,
    INSTR_SRL_K      = 7'd22,
    INSTR_RL_K       = 7'd23,
    INSTR_ADDI_IL    = 7'd24,
    INSTR_SUBI_IL    = 7'd25,
    INSTR_CMPI_IL    = 7'd26,
    INSTR_ANDI_IL    = 7'd27,
    INSTR_ORI_IL     = 7'd28,
    INSTR_XORI_IL    = 7'd29,
    INSTR_MOVE_RR    = 7'd30,
    INSTR_NOP        = 7'd31,
    INSTR_ADDC_RR    = 7'd32,
    INSTR_SUBB_RR    = 7'd33,
    INSTR_JRCC_LONG  = 7'd34,

    INSTR_JUMP_RS    = 7'd35,
    INSTR_DSJ        = 7'd36,
    INSTR_DSJEQ      = 7'd37,
    INSTR_DSJNE      = 7'd38,
    INSTR_JACC       = 7'd39,

    INSTR_DSJS       = 7'd40,

    INSTR_ABS        = 7'd41,
    INSTR_NEGB       = 7'd42,
    INSTR_BTST_K     = 7'd43,
    INSTR_BTST_RR    = 7'd44,
    INSTR_CLRC       = 7'd45,
    INSTR_SETC       = 7'd46,
    INSTR_GETST      = 7'd47,
    INSTR_PUTST      = 7'd48,
    INSTR_SLA_RR     = 7'd49,
    INSTR_SLL_RR     = 7'd50,
    INSTR_SRA_RR     = 7'd51,
    INSTR_SRL_RR     = 7'd52,
    INSTR_RL_RR      = 7'd53,
    INSTR_GETPC      = 7'd54,
    INSTR_EXGPC      = 7'd55,
    INSTR_REV        = 7'd56,
    INSTR_LMO_RR     = 7'd57,

    INSTR_SETF       = 7'd58,

    INSTR_SEXT       = 7'd59,

    INSTR_ZEXT       = 7'd60,

    INSTR_EXGF       = 7'd61,

    INSTR_DINT       = 7'd62,
    INSTR_EINT       = 7'd63,
    INSTR_PUSHST     = 7'd64,
    INSTR_POPST      = 7'd65,
    INSTR_CALL_RS    = 7'd66,

    INSTR_RETS       = 7'd67,

    INSTR_CALLA      = 7'd68,

    INSTR_CALLR      = 7'd69,

    INSTR_RETI       = 7'd70,

    INSTR_TRAP       = 7'd71,

    INSTR_MMTM       = 7'd72,

    INSTR_MMFM       = 7'd73,

    INSTR_MOVE_FIELD_STORE = 7'd74,

    INSTR_MOVE_FIELD_LOAD  = 7'd75,

    INSTR_MOVE_FIELD_M2M   = 7'd76,

    INSTR_MOVE_ABS_STORE   = 7'd77,

    INSTR_MOVE_ABS_LOAD    = 7'd78,

    INSTR_MOVE_OFF_STORE   = 7'd79,

    INSTR_MOVE_OFF_LOAD    = 7'd80,

    INSTR_MOVX             = 7'd81,

    INSTR_MOVY             = 7'd82,

    INSTR_ADDXY            = 7'd83,

    INSTR_SUBXY            = 7'd84,

    INSTR_CMPXY            = 7'd85,

    INSTR_CPW              = 7'd86,

    INSTR_MPYS             = 7'd87,

    INSTR_MPYU             = 7'd88,

    INSTR_DIVU             = 7'd89,

    INSTR_MODU             = 7'd90,

    INSTR_DIVS             = 7'd91,

    INSTR_MODS             = 7'd92,

    INSTR_CVXYL            = 7'd93,

    INSTR_FILL_L           = 7'd94,

    INSTR_FILL_XY          = 7'd95,

    INSTR_PIXBLT_LL        = 7'd96,

    INSTR_DRAV             = 7'd97,

    INSTR_LINE             = 7'd98,

    INSTR_MOVB_OFF_M2M     = 7'd99,

    INSTR_MOVB_ABS_M2M     = 7'd100,

    INSTR_MOVE_OFF_M2M_PI  = 7'd101,

    INSTR_MOVE_ABS_M2M_PI  = 7'd102,

    INSTR_EMU              = 7'd103,
    INSTR_MOVE_ABS_M2M     = 7'd104,

    INSTR_MOVE_OFF_M2M     = 7'd105

  } instr_class_t;

  parameter logic [3:0] CC_UC = 4'b0000;
  parameter logic [3:0] CC_LO = 4'b0001;
  parameter logic [3:0] CC_LS = 4'b0010;
  parameter logic [3:0] CC_HI = 4'b0011;
  parameter logic [3:0] CC_LT = 4'b0100;
  parameter logic [3:0] CC_GE = 4'b0101;
  parameter logic [3:0] CC_LE = 4'b0110;
  parameter logic [3:0] CC_GT = 4'b0111;
  parameter logic [3:0] CC_HS = 4'b1001;
  parameter logic [3:0] CC_EQ = 4'b1010;
  parameter logic [3:0] CC_NE = 4'b1011;

  parameter logic [3:0] CC_C  = 4'b1000;
  parameter logic [3:0] CC_V  = 4'b1100;
  parameter logic [3:0] CC_NV = 4'b1101;
  parameter logic [3:0] CC_N  = 4'b1110;
  parameter logic [3:0] CC_NN = 4'b1111;

  typedef enum logic [1:0] {
    MV_ADDR_NONE    = 2'b00,
    MV_ADDR_POSTINC = 2'b01,
    MV_ADDR_PREDEC  = 2'b10
  } move_addr_mode_t;

  typedef struct packed {
    logic          illegal;
    logic          illegal_trap;
    instr_class_t  iclass;
    reg_file_t     rd_file;

    reg_idx_t      rd_idx;
    reg_idx_t      rs_idx;
    reg_file_t     rs_file;

    logic          needs_imm16;
    logic          needs_imm32;
    logic          needs_imm64;
    logic          imm_sign_extend;
    alu_op_t       alu_op;
    shift_op_t     shift_op;
    logic          use_shifter;
    logic [4:0]    k5;
    logic [3:0]    branch_cc;
    logic          wb_reg_en;
    logic          wb_flags_en;

    alu_flags_t    wb_flag_mask;

    logic          needs_memory_op;

    move_addr_mode_t move_mode;

    logic          force_byte;

    logic          force_pixel;

    logic          xy_addr;

    logic          blt_src_xy;
    logic          blt_dst_xy;

    logic          blt_binary;
  } decoded_instr_t;

endpackage : tms34010_pkg
`default_nettype wire
