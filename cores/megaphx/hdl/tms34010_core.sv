// Synthesis notes:

`default_nettype none
module tms34010_core
  import tms34010_pkg::*;
(
  input  logic                                clk,
  input  logic                                vclk_i,
  input  logic                                rst,
  input  logic                                vclk_rst_i,
  input  logic                                video_hsync_n_i,
  input  logic                                video_vsync_n_i,

  output logic                                mem_req,
  output logic                                mem_we,
  output logic [ADDR_WIDTH-1:0]               mem_addr,
  output logic [FIELD_SIZE_WIDTH-1:0]         mem_size,
  output logic [DATA_WIDTH-1:0]               mem_wdata,
  output logic                                mem_iaq,
  output logic                                mem_srt,
  output logic                                mem_is_io,
  output logic                                mem_io_we,
  output local_word_t                         mem_io_rdata,
  input  logic [DATA_WIDTH-1:0]               mem_rdata,
  input  logic                                mem_ack,

  input  logic                                run_emu_n_i,
  output logic                                emua_n_o,

  input  logic                                hcs_n_i,
  input  logic                                host_req_i,
  input  logic                                host_we_i,
  input  host_reg_sel_t                       host_reg_i,
  input  logic [1:0]                          host_be_i,
  input  local_word_t                         host_wdata_i,
  output local_word_t                         host_rdata_o,
  output logic                                host_ack_o,
  output logic                                host_busy_o,
  output logic                                hint_n_o,

  output logic                                host_mem_req_o,
  output logic                                host_mem_we_o,
  output logic [ADDR_WIDTH-1:0]               host_mem_addr_o,
  output local_word_t                         host_mem_wdata_o,
  output logic                                host_mem_is_io_o,
  output local_word_t                         host_mem_io_rdata_o,
  input  local_word_t                         host_mem_rdata_i,
  input  logic                                host_mem_ack_i,

  input  logic                                lint1_n_i,
  input  logic                                lint2_n_i,
  input  logic                                dpyint_set_i,

  output logic                                refresh_req_o,
  output logic [7:0]                          refresh_row_o,
  output logic                                refresh_cbr_o,

  output logic                                video_hsync_o,
  output logic                                video_vsync_o,
  output logic                                video_hblank_o,
  output logic                                video_vblank_o,
  output logic                                video_blank_o,
  output logic                                video_hsync_oe_o,
  output logic                                video_vsync_oe_o,

  output logic                                screen_refresh_req_o,
  input  logic                                screen_refresh_ack_i,
  output logic [13:0]                         screen_refresh_srfaddr_o,
  output logic [15:0]                         screen_refresh_dpytap_o,
  output logic                                screen_refresh_org_o,

  output core_state_t                         state_o,
  output logic [ADDR_WIDTH-1:0]               pc_o,
  output instr_word_t                         instr_word_o,
  output logic                                illegal_opcode_o,

  output logic [15:0]                         dbg_vcount_o,
  output logic                                dbg_die_o,
  output logic                                dbg_dpyint_pulse_o,
  output logic                                dbg_iowr_o,
  output logic [4:0]                          dbg_iowr_idx_o,
  output logic [15:0]                         dbg_iowr_data_o,
  output logic                                dbg_iowr2_o,
  output logic [4:0]                          dbg_iowr2_idx_o,
  output logic [15:0]                         dbg_iowr2_data_o,
  output logic                                dbg_iowr_host_o
);

  function automatic logic [DATA_WIDTH-1:0] ppop_apply(
      input logic [DATA_WIDTH-1:0] src,
      input logic [DATA_WIDTH-1:0] dest,
      input logic [4:0]            ppop,
      input logic [DATA_WIDTH-1:0] fmask);
    logic [DATA_WIDTH-1:0] sp, dp, addsum;
    sp     = src  & fmask;
    dp     = dest & fmask;
    addsum = dp + sp;
    unique case (ppop)
      5'h00:   ppop_apply = src;
      5'h01:   ppop_apply = src &  dest;
      5'h02:   ppop_apply = src & ~dest;
      5'h03:   ppop_apply = '0;
      5'h04:   ppop_apply = src | ~dest;
      5'h05:   ppop_apply = ~(src ^ dest);
      5'h06:   ppop_apply = ~dest;
      5'h07:   ppop_apply = ~(src | dest);
      5'h08:   ppop_apply = src |  dest;
      5'h09:   ppop_apply = dest;
      5'h0A:   ppop_apply = src ^  dest;
      5'h0B:   ppop_apply = ~src & dest;
      5'h0C:   ppop_apply = '1;
      5'h0D:   ppop_apply = ~src | dest;
      5'h0E:   ppop_apply = ~(src & dest);
      5'h0F:   ppop_apply = ~src;
      5'h10:   ppop_apply = addsum;
      5'h11:   ppop_apply = (addsum > fmask) ? fmask : addsum;
      5'h12:   ppop_apply = dp - sp;
      5'h13:   ppop_apply = (dp >= sp) ? (dp - sp) : '0;
      5'h14:   ppop_apply = (dp >= sp) ? dp : sp;
      5'h15:   ppop_apply = (dp <= sp) ? dp : sp;
      default: ppop_apply = src;
    endcase
  endfunction

  logic [DATA_WIDTH-1:0] pixel_ppop_src;
  logic [DATA_WIDTH-1:0] pixel_ppop_dest;
  logic [DATA_WIDTH-1:0] pixel_ppop_fmask;
  logic [DATA_WIDTH-1:0] pixel_ppop_result;
  logic [DATA_WIDTH-1:0] pixel_ppop_raw_dest;
  logic [DATA_WIDTH-1:0] pixel_ppop_pmask;
  logic [DATA_WIDTH-1:0] pixel_ppop_merged;
  logic [DATA_WIDTH-1:0] pixel_size_mask_q;
  logic [15:0]           pixel_plane_mask_q;
  logic [4:0]            pixel_ppop_code_q;
  logic                  pixel_transp_en_q;
  logic                  pixel_ppop_inhibit;
  logic                  pixel_ppop_transp;

  function automatic logic [DATA_WIDTH-1:0] aligned_color(
      input logic [DATA_WIDTH-1:0] color,
      input logic [ADDR_WIDTH-1:0] destination_address,
      input logic [DATA_WIDTH-1:0] mask);
    aligned_color = (color >> destination_address[3:0]) & mask;
  endfunction

  function automatic logic [DATA_WIDTH-1:0] aligned_pmask(
      input logic [15:0] plane_mask,
      input logic [ADDR_WIDTH-1:0] pixel_address,
      input logic [DATA_WIDTH-1:0] mask);
    aligned_pmask =
        ({{(DATA_WIDTH-16){1'b0}}, plane_mask} >> pixel_address[3:0])
        & mask;
  endfunction

  logic                  pc_advance_en;
  logic                  pc_load_en;
  logic [ADDR_WIDTH-1:0] pc_load_value;
  logic [ADDR_WIDTH-1:0] pc_value;

  tms34010_pc u_pc (
    .clk            (clk),
    .rst            (rst),
    .load_en        (pc_load_en),
    .load_value     (pc_load_value),
    .advance_en     (pc_advance_en),
    .advance_amount (PC_ADVANCE_WIDTH'(INSTR_WORD_BITS)),
    .pc_o           (pc_value)
  );

  core_state_t state_q;
  core_state_t state_d;

  logic fetch_busy_q;
  always_ff @(posedge clk) begin
    if (rst) fetch_busy_q <= 1'b0;
    else     fetch_busy_q <= (state_q == CORE_FETCH) && mem_req && !mem_ack;
  end

  always_ff @(posedge clk) begin
    if (rst) begin
      state_q <= CORE_RESET;
    end else begin
      state_q <= state_d;
    end
  end

  // Quartus 17 needs the intentionally multi-cycle decoder boundary to remain

  (* preserve *) instr_word_t instr_word_q;
  decoded_instr_t            decoded_comb;
  (* preserve *) decoded_instr_t decoded;

  always_ff @(posedge clk) begin
    if (rst) begin
      instr_word_q <= '0;
    end else if (state_q == CORE_FETCH && mem_ack) begin
      instr_word_q <= mem_rdata_eff[INSTR_WORD_WIDTH-1:0];
    end
  end

  tms34010_decode u_decode (
    .instr  (instr_word_q),
    .decoded(decoded_comb)
  );

  always_ff @(posedge clk) begin
    if (rst) begin
      decoded <= '0;
    end else if (state_q == CORE_DECODE_WAIT) begin
      decoded <= decoded_comb;
    end
  end

  logic illegal_q;
  always_ff @(posedge clk) begin
    if (rst) begin
      illegal_q <= 1'b0;
    end else if (state_q == CORE_DISPATCH && decoded.illegal) begin
      illegal_q <= 1'b1;
    end
  end

  logic [ADDR_WIDTH-1:0] branch_target_short;
  logic signed [INSTR_WORD_WIDTH-1:0] disp_signed_short;

  assign disp_signed_short = $signed({{4{instr_word_q[7]}},
                                      instr_word_q[7:0], 4'h0});
  assign branch_target_short = pc_value + ADDR_WIDTH'(disp_signed_short);

  instr_word_t imm_lo_q;
  instr_word_t imm_hi_q;
  instr_word_t imm_ext_lo_q;
  instr_word_t imm_ext_hi_q;

  logic [ADDR_WIDTH-1:0]   branch_target_long;
  logic signed [19:0]      disp_signed_20;
  assign disp_signed_20   = $signed({imm_lo_q, 4'h0});
  assign branch_target_long = pc_value + ADDR_WIDTH'(disp_signed_20);

  logic [ADDR_WIDTH-1:0] branch_target_jacc;
  assign branch_target_jacc = {imm_hi_q, imm_lo_q[INSTR_WORD_WIDTH-1:4], 4'h0};

  logic [ADDR_WIDTH-1:0] branch_target_dsjs;
  logic signed [9:0]     dsjs_disp_bits;
  logic signed [9:0]     dsjs_disp_magnitude;

  assign dsjs_disp_magnitude =
      $signed({1'b0, instr_word_q[9:5], 4'h0});
  assign dsjs_disp_bits = instr_word_q[10]
                        ? -dsjs_disp_magnitude
                        :  dsjs_disp_magnitude;
  assign branch_target_dsjs = pc_value + ADDR_WIDTH'(dsjs_disp_bits);

  logic [1:0]            mem_op_step;
  logic [DATA_WIDTH-1:0] popped_st_q;
  logic [DATA_WIDTH-1:0] popped_pc_q;

  logic [DATA_WIDTH-1:0] move_data_q;

  logic trap_skip_push;
  assign trap_skip_push = (decoded.iclass == INSTR_TRAP) && (decoded.k5 == 5'd0);

  always_ff @(posedge clk) begin
    if (rst) begin
      mem_op_step <= 2'd0;
      popped_st_q <= '0;
      popped_pc_q <= '0;
      move_data_q <= '0;
      pix_dest_q  <= '0;
    end else if (state_q == CORE_MEMORY && mem_ack) begin

      if (((decoded.iclass == INSTR_MOVE_FIELD_M2M)
        || (decoded.iclass == INSTR_MOVE_OFF_M2M_PI)
        || (decoded.iclass == INSTR_MOVE_ABS_M2M_PI)
        || (decoded.iclass == INSTR_MOVB_OFF_M2M)
        || (decoded.iclass == INSTR_MOVB_ABS_M2M)
        || (decoded.iclass == INSTR_MOVE_OFF_M2M)
        || (decoded.iclass == INSTR_MOVE_ABS_M2M))
       && mem_op_step == 2'd0) begin
        move_data_q <= mem_rdata_eff;
      end

      if (pixt_m2m_rmw && mem_op_step == 2'd1)
        pix_dest_q <= mem_rdata_eff;

      if (decoded.iclass == INSTR_MOVE_FIELD_STORE && pixt_rmw && mem_op_step == 2'd0) begin
        pix_dest_q <= mem_rdata_eff;
      end

      if (decoded.iclass == INSTR_RETI) begin
        if (mem_op_step == 2'd0) popped_st_q <= mem_rdata_eff;
        if (mem_op_step == 2'd1) popped_pc_q <= mem_rdata_eff;
      end

      if (decoded.iclass == INSTR_TRAP) begin
        if (trap_skip_push) begin
          if (mem_op_step == 2'd0) popped_pc_q <= mem_rdata_eff;
        end else begin
          if (mem_op_step == 2'd2) popped_pc_q <= mem_rdata_eff;
        end
      end

      unique case (decoded.iclass)
        INSTR_RETI: mem_op_step <= (mem_op_step == 2'd1) ? 2'd0 : mem_op_step + 2'd1;
        INSTR_TRAP: mem_op_step <= (trap_skip_push || mem_op_step == 2'd2)
                                 ? 2'd0
                                 : mem_op_step + 2'd1;
        INSTR_MOVE_FIELD_M2M,
        INSTR_MOVE_OFF_M2M_PI,
        INSTR_MOVE_ABS_M2M_PI,
        INSTR_MOVB_OFF_M2M,
        INSTR_MOVB_ABS_M2M,
        INSTR_MOVE_OFF_M2M,
        INSTR_MOVE_ABS_M2M:
                    mem_op_step <=
                        (mem_op_step
                         == (pixt_m2m_rmw ? 2'd2 : 2'd1))
                          ? 2'd0 : mem_op_step + 2'd1;

        INSTR_MOVE_FIELD_STORE:
                    mem_op_step <= (pixt_rmw && mem_op_step == 2'd0) ? 2'd1 : 2'd0;
        default:    mem_op_step <= 2'd0;
      endcase
    end else if (state_q == CORE_INT_VECTOR && mem_ack) begin

      popped_pc_q <= mem_rdata_eff;
      mem_op_step <= 2'd0;
    end else if (state_q != CORE_MEMORY) begin

      mem_op_step <= 2'd0;
    end
  end

  logic [DATA_WIDTH-1:0] fill_dptch_q, fill_color_q, fill_daddr_raw_q;
  logic [15:0]           fill_dx_q, fill_dy_q;
  logic [DATA_WIDTH-1:0] fill_addr_q, fill_row_base_q, fill_result_q;
  logic [15:0]           fill_x_q, fill_y_q;
  logic [DATA_WIDTH-1:0] fill_psize_ext;
  logic [DATA_WIDTH-1:0] fill_next_addr;
  logic                  fill_empty, fill_row_end, fill_done;
  logic                  fill_checkpoint_due;
  logic                  array_resume;

  logic                  pixel_dest_read_required;
  assign fill_psize_ext = DATA_WIDTH'(io_psize[FIELD_SIZE_WIDTH-1:0]);
  assign fill_empty     = (fill_dx_q == 16'd0) || (fill_dy_q == 16'd0);
  assign fill_row_end   = !fill_empty && (fill_x_q == fill_dx_q - 16'd1);
  assign fill_done      = fill_row_end
                       && (fill_y_q == fill_dy_q - 16'd1);
  assign fill_next_addr = fill_addr_q + fill_psize_ext;

  assign fill_checkpoint_due = !fill_done
                             && (fill_row_end
                                 || (fill_next_addr[3:0] == 4'd0));
  assign pixel_dest_read_required =
      (io_control[CTRL_PPOP_HI:CTRL_PPOP_LO] != 5'd0)
      || io_control[CTRL_T_BIT]
      || (io_pmask != 16'h0000);

  logic [4:0]            fill_xy_yshift;
  logic [DATA_WIDTH-1:0] fill_xy_linear, fill_start;
  assign fill_xy_yshift = 5'd31 - io_convdp[4:0];
  assign fill_xy_linear =
      (({{16{fill_daddr_raw_q[DATA_WIDTH-1]}}, fill_daddr_raw_q[DATA_WIDTH-1:16]} << fill_xy_yshift)
       + ({{16{fill_daddr_raw_q[15]}}, fill_daddr_raw_q[15:0]} << pix_xy_xsh))
      + rf_rs3_data;
  assign fill_start = fill_is_xy ? fill_xy_linear : fill_daddr_raw_q;

  logic                  fill_substep_q;
  logic                  fill_dest_read_q;
  logic [DATA_WIDTH-1:0] fill_dest_q;
  logic [DATA_WIDTH-1:0] fill_pixel_mask, fill_pmask_field;

  logic [DATA_WIDTH-1:0] fill_wstart_q, fill_wend_q;
  logic                  fill_win_en_q;
  logic                  fill_w2_q;
  logic                  fill_preclip_changed_q, fill_w3_empty_q;
  logic [15:0]           fill_px, fill_py;
  logic                  fill_in_window, fill_clip_out;
  assign fill_px = fill_daddr_raw_q[15:0]            + fill_x_q;
  assign fill_py = fill_daddr_raw_q[DATA_WIDTH-1:16] + fill_y_q;
  assign fill_in_window =
        ($signed(fill_px) >= $signed(fill_wstart_q[15:0])) && ($signed(fill_px) <= $signed(fill_wend_q[15:0]))
     && ($signed(fill_py) >= $signed(fill_wstart_q[DATA_WIDTH-1:16])) && ($signed(fill_py) <= $signed(fill_wend_q[DATA_WIDTH-1:16]));
  assign fill_clip_out = fill_win_en_q && !fill_in_window;

  logic                  fill_array_inside;
  logic [15:0]           fill_arr_x0, fill_arr_y0, fill_arr_x1, fill_arr_y1;
  assign fill_arr_x0 = fill_daddr_raw_q[15:0];
  assign fill_arr_y0 = fill_daddr_raw_q[DATA_WIDTH-1:16];
  assign fill_arr_x1 = fill_empty ? fill_arr_x0
                                  : fill_arr_x0 + fill_dx_q - 16'd1;
  assign fill_arr_y1 = fill_empty ? fill_arr_y0
                                  : fill_arr_y0 + fill_dy_q - 16'd1;
  assign fill_array_inside = !fill_empty
     &&
        ($signed(fill_arr_x0) >= $signed(rf_rs1_data[15:0])) && ($signed(fill_arr_x1) <= $signed(rf_rs2_data[15:0]))
     && ($signed(fill_arr_y0) >= $signed(rf_rs1_data[DATA_WIDTH-1:16])) && ($signed(fill_arr_y1) <= $signed(rf_rs2_data[DATA_WIDTH-1:16]));

  logic                  fill_clip_hit;
  logic [15:0]           fill_clip_x0, fill_clip_y0;
  logic [15:0]           fill_clip_x1, fill_clip_y1;
  logic [15:0]           fill_clip_dx, fill_clip_dy;
  logic [15:0]           fill_clip_left, fill_clip_top;
  logic [DATA_WIDTH-1:0] fill_clip_left_bits, fill_clip_top_bits;
  logic [DATA_WIDTH-1:0] fill_clip_start, fill_original_result;
  assign fill_clip_hit = !fill_empty
      && ($signed(rf_rs1_data[15:0]) <= $signed(rf_rs2_data[15:0]))
      && (rf_rs1_data[DATA_WIDTH-1:16]
          <= rf_rs2_data[DATA_WIDTH-1:16])
      && !(
        ($signed(fill_arr_x1) < $signed(rf_rs1_data[15:0])) || ($signed(fill_arr_x0) > $signed(rf_rs2_data[15:0]))
     || ($signed(fill_arr_y1) < $signed(rf_rs1_data[DATA_WIDTH-1:16]))
     || ($signed(fill_arr_y0) > $signed(rf_rs2_data[DATA_WIDTH-1:16])));
  assign fill_clip_x0 = ($signed(fill_arr_x0) > $signed(rf_rs1_data[15:0]))
                      ? fill_arr_x0 : rf_rs1_data[15:0];
  assign fill_clip_y0 = ($signed(fill_arr_y0) > $signed(rf_rs1_data[DATA_WIDTH-1:16]))
                      ? fill_arr_y0 : rf_rs1_data[DATA_WIDTH-1:16];
  assign fill_clip_x1 = ($signed(fill_arr_x1) < $signed(rf_rs2_data[15:0]))
                      ? fill_arr_x1 : rf_rs2_data[15:0];
  assign fill_clip_y1 = ($signed(fill_arr_y1) < $signed(rf_rs2_data[DATA_WIDTH-1:16]))
                      ? fill_arr_y1 : rf_rs2_data[DATA_WIDTH-1:16];
  assign fill_clip_dx = fill_clip_hit
                      ? fill_clip_x1 - fill_clip_x0 + 16'd1 : 16'd0;
  assign fill_clip_dy = fill_clip_hit
                      ? fill_clip_y1 - fill_clip_y0 + 16'd1 : 16'd0;
  assign fill_clip_left = fill_clip_hit
                        ? fill_clip_x0 - fill_arr_x0 : 16'd0;
  assign fill_clip_top = fill_clip_hit
                       ? fill_clip_y0 - fill_arr_y0 : 16'd0;
  assign fill_clip_left_bits = {{16{1'b0}}, fill_clip_left} << pix_xy_xsh;
  assign fill_clip_top_bits =
      {{16{1'b0}}, fill_clip_top} << (5'd31 - io_convdp[4:0]);
  assign fill_clip_start = fill_addr_q
                         + fill_clip_left_bits + fill_clip_top_bits;
  assign fill_original_result = fill_addr_q
      + ({{16{1'b0}}, fill_dy_q - 16'd1} << (5'd31 - io_convdp[4:0]))
      + ({{16{1'b0}}, fill_dx_q} << pix_xy_xsh);

  logic fill_w1_q, fill_array_hit;
  logic [15:0] fill_common_x0, fill_common_y0;
  logic [15:0] fill_common_x1, fill_common_y1;
  logic [DATA_WIDTH-1:0] fill_common_daddr, fill_common_dydx;
  assign fill_array_hit = !fill_empty
      && ($signed(fill_wstart_q[15:0]) <= $signed(fill_wend_q[15:0]))
      && (fill_wstart_q[DATA_WIDTH-1:16]
          <= fill_wend_q[DATA_WIDTH-1:16])
      && !(
        ($signed(fill_arr_x1) < $signed(fill_wstart_q[15:0])) || ($signed(fill_arr_x0) > $signed(fill_wend_q[15:0]))
     || ($signed(fill_arr_y1) < $signed(fill_wstart_q[DATA_WIDTH-1:16])) || ($signed(fill_arr_y0) > $signed(fill_wend_q[DATA_WIDTH-1:16])));
  assign fill_common_x0 = ($signed(fill_arr_x0) > $signed(fill_wstart_q[15:0]))
                        ? fill_arr_x0 : fill_wstart_q[15:0];
  assign fill_common_y0 = ($signed(fill_arr_y0) > $signed(fill_wstart_q[DATA_WIDTH-1:16]))
                        ? fill_arr_y0 : fill_wstart_q[DATA_WIDTH-1:16];
  assign fill_common_x1 = ($signed(fill_arr_x1) < $signed(fill_wend_q[15:0]))
                        ? fill_arr_x1 : fill_wend_q[15:0];
  assign fill_common_y1 = ($signed(fill_arr_y1) < $signed(fill_wend_q[DATA_WIDTH-1:16]))
                        ? fill_arr_y1 : fill_wend_q[DATA_WIDTH-1:16];
  assign fill_common_daddr = {fill_common_y0, fill_common_x0};
  assign fill_common_dydx = {
      fill_common_y1 - fill_common_y0 + 16'd1,
      fill_common_x1 - fill_common_x0 + 16'd1
  };

  logic fill_win_flag_wb, fill_win_violation;

  logic drav_win_wb;
  assign drav_win_wb = (state_q == CORE_WRITEBACK) && is_drav && (drav_w_q != 2'd0);

  logic line_win_wb;
  assign line_win_wb = (state_q == CORE_LINE_WB_D) && line_win_en;

  logic pixt_win_wb;
  assign pixt_win_wb = (state_q == CORE_WRITEBACK) && pixt_xy_win;
  assign fill_win_violation = (state_q == CORE_FILL_WIN_MISS)
                            || (state_q == CORE_PBLT_WIN_MISS)
                            || ((state_q == CORE_FILL_WIN_HIT) && !fill_array_hit)
                            || ((state_q == CORE_PBLT_WIN_HIT) && !pblt_array_hit)
                            || ((state_q == CORE_FILL_WB) && fill_win_en_q
                                && fill_preclip_changed_q)
                            || ((state_q == CORE_PBLT_WB2) && pblt_win_en_q
                                && pblt_preclip_changed_q)
                            || (drav_win_wb && !drav_inside_q)
                            || (line_win_wb && !line_last_inside_q)
                            || (pixt_win_wb && !pixt_inside_q);
  assign fill_win_flag_wb   = (state_q == CORE_FILL_WIN_MISS)
                            || ((state_q == CORE_FILL_WB)
                                && (fill_w2_q || fill_win_en_q))
                            || (state_q == CORE_PBLT_WIN_MISS)
                            || ((state_q == CORE_PBLT_WB2)
                                && (pblt_w2_q || pblt_win_en_q))
                            || (state_q == CORE_FILL_WIN_HIT)
                            || (state_q == CORE_PBLT_WIN_HIT)
                            || drav_win_wb
                            || line_win_wb
                            || pixt_win_wb;

  assign wvp_set = (state_q == CORE_FILL_WIN_MISS)
                 || (state_q == CORE_PBLT_WIN_MISS)
                 || ((state_q == CORE_FILL_WIN_HIT) && fill_array_hit)
                 || ((state_q == CORE_PBLT_WIN_HIT) && pblt_array_hit)
                 || (drav_win_wb && (((drav_w_q == 2'd1) && drav_inside_q)
                                  || ((drav_w_q == 2'd2) && !drav_inside_q)))
                 || (line_win_wb && line_aborted_q)
                 || (pixt_win_wb && (((io_control[CTRL_W_HI:CTRL_W_LO] == 2'd1) && pixt_inside_q)
                                  || ((io_control[CTRL_W_HI:CTRL_W_LO] == 2'd2) && !pixt_inside_q)));
  assign fill_pixel_mask  = (32'd1 << io_psize[FIELD_SIZE_WIDTH-1:0]) - 32'd1;
  assign fill_pmask_field = aligned_pmask(pixel_plane_mask_q, fill_addr_q,
                                          fill_pixel_mask);

  always_ff @(posedge clk) begin
    if (rst) begin
      fill_dptch_q     <= '0;
      fill_color_q     <= '0;
      fill_daddr_raw_q <= '0;
      fill_dx_q        <= '0;
      fill_dy_q        <= '0;
      fill_addr_q      <= '0;
      fill_row_base_q  <= '0;
      fill_result_q    <= '0;
      fill_x_q         <= '0;
      fill_y_q         <= '0;
      fill_substep_q   <= 1'b0;
      fill_dest_read_q <= 1'b0;
      fill_dest_q      <= '0;
      fill_wstart_q    <= '0;
      fill_wend_q      <= '0;
      fill_win_en_q    <= 1'b0;
      fill_w2_q        <= 1'b0;
      fill_w1_q        <= 1'b0;
      fill_preclip_changed_q <= 1'b0;
      fill_w3_empty_q  <= 1'b0;
    end else begin

      if (state_q == CORE_EXECUTE && is_fill) begin
        if (array_resume) begin

          fill_addr_q     <= rf_rs2_data;
          fill_row_base_q <= rf_rs2_data
                           - ({{16{1'b0}}, rf_rs3_data[15:0]}
                              << pix_xy_xsh);
          fill_x_q        <= rf_rs3_data[15:0];
          fill_y_q        <= rf_rs3_data[DATA_WIDTH-1:16];
        end else begin
          fill_daddr_raw_q <= rf_rs1_data;
          fill_dptch_q     <= rf_rs2_data;
          fill_dx_q        <= rf_rs3_data[15:0];
          fill_dy_q        <= rf_rs3_data[DATA_WIDTH-1:16];
          fill_x_q         <= 16'd0;
          fill_y_q         <= 16'd0;
        end
        fill_win_en_q    <= fill_is_xy &&
                            (io_control[CTRL_W_HI:CTRL_W_LO] == 2'd3);
        fill_w2_q        <= !array_resume && fill_is_xy &&
                            (io_control[CTRL_W_HI:CTRL_W_LO] == 2'd2);
        fill_w1_q        <= !array_resume && fill_is_xy &&
                            (io_control[CTRL_W_HI:CTRL_W_LO] == 2'd1);
        fill_dest_read_q <= pixel_dest_read_required;
        fill_preclip_changed_q <= 1'b0;
        fill_w3_empty_q  <= 1'b0;
      end
      if (state_q == CORE_ARRAY_RESUME1 && is_fill) begin

        fill_dptch_q <= rf_rs2_data;
        fill_dx_q    <= rf_rs3_data[15:0];
        fill_dy_q    <= rf_rs3_data[DATA_WIDTH-1:16];
      end
      if (state_q == CORE_ARRAY_RESUME2 && is_fill) begin

        fill_result_q    <= rf_rs1_data;
        fill_daddr_raw_q <= rf_rs3_data;
      end
      if (state_q == CORE_ARRAY_RESUME3 && is_fill) begin

        fill_wstart_q <= rf_rs1_data;
        fill_wend_q   <= rf_rs2_data;
        fill_preclip_changed_q <= fill_win_en_q
                               && (rf_rs3_data != {fill_dy_q, fill_dx_q});
      end
      if (state_q == CORE_ARRAY_RESUME4 && is_fill) begin

        fill_color_q   <= rf_rs2_data;
        fill_substep_q <= !fill_dest_read_q;
      end

      if (state_q == CORE_FILL_SETUP_WIN) begin
        fill_wstart_q <= rf_rs1_data;
        fill_wend_q   <= rf_rs2_data;
        if (fill_win_en_q) begin
          fill_preclip_changed_q <= !fill_array_inside;
          fill_w3_empty_q        <= !fill_clip_hit;
          if (fill_clip_hit) begin
            fill_daddr_raw_q <= {fill_clip_y0, fill_clip_x0};
            fill_dx_q        <= fill_clip_dx;
            fill_dy_q        <= fill_clip_dy;
            fill_addr_q      <= fill_clip_start;
            fill_row_base_q  <= fill_clip_start;
          end
          fill_result_q <= fill_original_result;
        end
      end

      if (state_q == CORE_FILL_SETUP) begin
        fill_color_q    <= rf_rs1_data;
        fill_addr_q     <= fill_start;
        fill_row_base_q <= fill_start;
        fill_result_q   <= fill_start;
        fill_substep_q  <= !fill_dest_read_q;
      end

      if (state_q == CORE_FILL && mem_ack) begin
        if (!fill_substep_q) begin

          fill_dest_q <= mem_rdata_eff;
          fill_substep_q <= 1'b1;
        end else begin
          fill_substep_q <= !fill_dest_read_q;

          fill_addr_q <= fill_addr_q + fill_psize_ext;
          if (fill_row_end && !fill_done) begin

            fill_y_q        <= fill_y_q + 16'd1;
            fill_row_base_q <= fill_row_base_q + fill_dptch_q;
            fill_addr_q     <= fill_row_base_q + fill_dptch_q;
            fill_x_q        <= 16'd0;
          end else if (!fill_done) begin
            fill_x_q <= fill_x_q + 16'd1;
          end

        end
      end
    end
  end

  logic [DATA_WIDTH-1:0] pblt_sptch_q, pblt_dptch_q;
  logic [15:0]           pblt_dx_q, pblt_dy_q;
  logic [DATA_WIDTH-1:0] pblt_src_addr_q, pblt_dst_addr_q;
  logic [DATA_WIDTH-1:0] pblt_src_row_q, pblt_dst_row_q;
  logic [DATA_WIDTH-1:0] pblt_src_result_q, pblt_dst_result_q;
  logic [15:0]           pblt_x_q, pblt_y_q;
  logic [1:0]            pblt_substep_q;
  logic                  pblt_dest_read_q;
  logic                  pblt_hrev_q, pblt_vrev_q, pblt_auto_corner_q;
  logic [DATA_WIDTH-1:0] pblt_src_pix_q, pblt_dst_pix_q;
  logic [DATA_WIDTH-1:0] pblt_psize_ext, pblt_pixel_mask;
  logic [DATA_WIDTH-1:0] pblt_src_pmask_field, pblt_pmask_field;
  logic                  pblt_empty, pblt_row_end, pblt_done;

  logic [DATA_WIDTH-1:0] pblt_color0_q, pblt_color1_q;
  logic [DATA_WIDTH-1:0] pblt_src_eff, pblt_src_step;
  assign pblt_psize_ext   = DATA_WIDTH'(io_psize[FIELD_SIZE_WIDTH-1:0]);
  assign pblt_pixel_mask  = (32'd1 << io_psize[FIELD_SIZE_WIDTH-1:0]) - 32'd1;
  assign pblt_src_pmask_field = aligned_pmask(
      pixel_plane_mask_q, pblt_src_access_addr, pblt_pixel_mask);
  assign pblt_pmask_field = aligned_pmask(
      pixel_plane_mask_q, pblt_dst_access_addr, pblt_pixel_mask);
  assign pblt_empty       = (pblt_dx_q == 16'd0) || (pblt_dy_q == 16'd0);
  assign pblt_row_end     = !pblt_empty
                          && (pblt_x_q == pblt_dx_q - 16'd1);
  assign pblt_done        = pblt_row_end
                          && (pblt_y_q == pblt_dy_q - 16'd1);

  assign pblt_src_eff     = decoded.blt_binary
                          ? (aligned_color(
                               pblt_src_pix_q[0]
                                 ? pblt_color1_q : pblt_color0_q,
                               pblt_dst_access_addr, pblt_pixel_mask)
                             & ~pblt_pmask_field)
                          : (pblt_src_pix_q & ~pblt_src_pmask_field);

  assign pblt_src_step    = decoded.blt_binary ? 32'd1 : pblt_psize_ext;

  logic [DATA_WIDTH-1:0] pblt_dst_xy_raw_q, pblt_wstart_q, pblt_wend_q;
  logic                  pblt_win_en_q;
  logic                  pblt_w2_q;
  logic                  pblt_preclip_changed_q, pblt_w3_empty_q;
  logic [15:0]           pblt_px, pblt_py;
  logic [15:0]           pblt_col_index, pblt_row_index;
  logic                  pblt_in_window, pblt_clip_out;
  assign pblt_col_index = pblt_empty ? 16'd0
                         : pblt_hrev_q ? (pblt_dx_q - 16'd1 - pblt_x_q)
                                       : pblt_x_q;
  assign pblt_row_index = pblt_empty ? 16'd0
                         : pblt_vrev_q ? (pblt_dy_q - 16'd1 - pblt_y_q)
                                       : pblt_y_q;
  assign pblt_px = pblt_dst_xy_raw_q[15:0]            + pblt_col_index;
  assign pblt_py = pblt_dst_xy_raw_q[DATA_WIDTH-1:16] + pblt_row_index;
  assign pblt_in_window =
        ($signed(pblt_px) >= $signed(pblt_wstart_q[15:0])) && ($signed(pblt_px) <= $signed(pblt_wend_q[15:0]))
     && ($signed(pblt_py) >= $signed(pblt_wstart_q[DATA_WIDTH-1:16])) && ($signed(pblt_py) <= $signed(pblt_wend_q[DATA_WIDTH-1:16]));
  assign pblt_clip_out = pblt_win_en_q && !pblt_in_window;

  logic        pblt_array_inside;
  logic [15:0] pblt_arr_x0, pblt_arr_y0, pblt_arr_x1, pblt_arr_y1;
  assign pblt_arr_x0 = pblt_dst_xy_raw_q[15:0];
  assign pblt_arr_y0 = pblt_dst_xy_raw_q[DATA_WIDTH-1:16];
  assign pblt_arr_x1 = pblt_empty ? pblt_arr_x0
                                  : pblt_arr_x0 + pblt_dx_q - 16'd1;
  assign pblt_arr_y1 = pblt_empty ? pblt_arr_y0
                                  : pblt_arr_y0 + pblt_dy_q - 16'd1;
  assign pblt_array_inside = !pblt_empty
     &&
        ($signed(pblt_arr_x0) >= $signed(pblt_wstart_q[15:0]))
     && ($signed(pblt_arr_x1) <= $signed(pblt_wend_q[15:0]))
     && ($signed(pblt_arr_y0) >= $signed(pblt_wstart_q[DATA_WIDTH-1:16]))
     && ($signed(pblt_arr_y1) <= $signed(pblt_wend_q[DATA_WIDTH-1:16]));

  logic                  pblt_clip_hit;
  logic [15:0]           pblt_clip_x0, pblt_clip_y0;
  logic [15:0]           pblt_clip_x1, pblt_clip_y1;
  logic [15:0]           pblt_clip_dx, pblt_clip_dy;
  logic [15:0]           pblt_clip_left, pblt_clip_top;
  logic                  pblt_array_inside_q, pblt_clip_hit_q;
  logic [15:0]           pblt_clip_x0_q, pblt_clip_y0_q;
  logic [15:0]           pblt_clip_dx_q, pblt_clip_dy_q;
  logic [15:0]           pblt_clip_left_q, pblt_clip_top_q;
  logic [DATA_WIDTH-1:0] pblt_clip_src_left_bits, pblt_clip_dst_left_bits;
  logic [DATA_WIDTH-1:0] pblt_clip_src_top_bits, pblt_clip_dst_top_bits;
  logic [DATA_WIDTH-1:0] pblt_clip_src_default, pblt_clip_dst_default;
  logic [DATA_WIDTH-1:0] pblt_clip_src_h_adjust, pblt_clip_dst_h_adjust;
  logic [DATA_WIDTH-1:0] pblt_clip_src_v_adjust, pblt_clip_dst_v_adjust;
  logic [DATA_WIDTH-1:0] pblt_clip_src_default_q, pblt_clip_dst_default_q;
  logic [DATA_WIDTH-1:0] pblt_clip_src_h_adjust_q, pblt_clip_dst_h_adjust_q;
  logic [DATA_WIDTH-1:0] pblt_clip_src_v_adjust_q, pblt_clip_dst_v_adjust_q;
  logic [DATA_WIDTH-1:0] pblt_clip_src_corner, pblt_clip_dst_corner;
  logic [DATA_WIDTH-1:0] pblt_original_src_result, pblt_original_dst_result;
  assign pblt_clip_hit = !pblt_empty
      && ($signed(pblt_wstart_q[15:0]) <= $signed(pblt_wend_q[15:0]))
      && (pblt_wstart_q[DATA_WIDTH-1:16]
          <= pblt_wend_q[DATA_WIDTH-1:16])
      && !(
        ($signed(pblt_arr_x1) < $signed(pblt_wstart_q[15:0]))
     || ($signed(pblt_arr_x0) > $signed(pblt_wend_q[15:0]))
     || ($signed(pblt_arr_y1) < $signed(pblt_wstart_q[DATA_WIDTH-1:16]))
     || ($signed(pblt_arr_y0) > $signed(pblt_wend_q[DATA_WIDTH-1:16])));
  assign pblt_clip_x0 = ($signed(pblt_arr_x0) > $signed(pblt_wstart_q[15:0]))
                      ? pblt_arr_x0 : pblt_wstart_q[15:0];
  assign pblt_clip_y0 = ($signed(pblt_arr_y0) > $signed(pblt_wstart_q[DATA_WIDTH-1:16]))
                      ? pblt_arr_y0 : pblt_wstart_q[DATA_WIDTH-1:16];
  assign pblt_clip_x1 = ($signed(pblt_arr_x1) < $signed(pblt_wend_q[15:0]))
                      ? pblt_arr_x1 : pblt_wend_q[15:0];
  assign pblt_clip_y1 = ($signed(pblt_arr_y1) < $signed(pblt_wend_q[DATA_WIDTH-1:16]))
                      ? pblt_arr_y1 : pblt_wend_q[DATA_WIDTH-1:16];
  assign pblt_clip_dx = pblt_clip_hit
                      ? pblt_clip_x1 - pblt_clip_x0 + 16'd1 : 16'd0;
  assign pblt_clip_dy = pblt_clip_hit
                      ? pblt_clip_y1 - pblt_clip_y0 + 16'd1 : 16'd0;
  assign pblt_clip_left = pblt_clip_hit
                        ? pblt_clip_x0 - pblt_arr_x0 : 16'd0;
  assign pblt_clip_top = pblt_clip_hit
                       ? pblt_clip_y0 - pblt_arr_y0 : 16'd0;
  assign pblt_clip_src_left_bits =
      {{16{1'b0}}, pblt_clip_left_q}
      << (decoded.blt_binary ? 5'd0 : pix_xy_xsh);
  assign pblt_clip_dst_left_bits =
      {{16{1'b0}}, pblt_clip_left_q} << pix_xy_xsh;
  assign pblt_clip_src_top_bits =
      {{16{1'b0}}, pblt_clip_top_q} << (5'd31 - io_convsp[4:0]);
  assign pblt_clip_dst_top_bits =
      {{16{1'b0}}, pblt_clip_top_q} << (5'd31 - io_convdp[4:0]);
  assign pblt_clip_src_default = pblt_src_result_q
                                + pblt_clip_src_left_bits
                                + pblt_clip_src_top_bits;
  assign pblt_clip_dst_default = pblt_dst_result_q
                                + pblt_clip_dst_left_bits
                                + pblt_clip_dst_top_bits;
  assign pblt_clip_src_h_adjust =
      {{16{1'b0}}, pblt_clip_dx_q}
      << (decoded.blt_binary ? 5'd0 : pix_xy_xsh);
  assign pblt_clip_dst_h_adjust =
      {{16{1'b0}}, pblt_clip_dx_q} << pix_xy_xsh;
  assign pblt_clip_src_v_adjust =
      {{16{1'b0}}, (pblt_clip_hit_q ? pblt_clip_dy_q - 16'd1 : 16'd0)}
      << (5'd31 - io_convsp[4:0]);
  assign pblt_clip_dst_v_adjust =
      {{16{1'b0}}, (pblt_clip_hit_q ? pblt_clip_dy_q - 16'd1 : 16'd0)}
      << (5'd31 - io_convdp[4:0]);
  assign pblt_clip_src_corner = pblt_clip_src_default_q
      + (pblt_hrev_q ? pblt_clip_src_h_adjust_q : 32'd0)
      + (pblt_vrev_q ? pblt_clip_src_v_adjust_q : 32'd0);
  assign pblt_clip_dst_corner = pblt_clip_dst_default_q
      + (pblt_hrev_q ? pblt_clip_dst_h_adjust_q : 32'd0)
      + (pblt_vrev_q ? pblt_clip_dst_v_adjust_q : 32'd0);
  assign pblt_original_src_result = pblt_src_result_q
      + ({{16{1'b0}}, pblt_dy_q} << (5'd31 - io_convsp[4:0]));
  assign pblt_original_dst_result = pblt_dst_result_q
      + ({{16{1'b0}}, pblt_dy_q} << (5'd31 - io_convdp[4:0]));

  logic pblt_w1_q, pblt_array_hit;
  logic [15:0] pblt_common_x0, pblt_common_y0;
  logic [15:0] pblt_common_x1, pblt_common_y1;
  logic [DATA_WIDTH-1:0] pblt_common_daddr, pblt_common_dydx;
  assign pblt_array_hit = !pblt_empty
      && ($signed(pblt_wstart_q[15:0]) <= $signed(pblt_wend_q[15:0]))
      && (pblt_wstart_q[DATA_WIDTH-1:16]
          <= pblt_wend_q[DATA_WIDTH-1:16])
      && !(
        ($signed(pblt_arr_x1) < $signed(pblt_wstart_q[15:0])) || ($signed(pblt_arr_x0) > $signed(pblt_wend_q[15:0]))
     || ($signed(pblt_arr_y1) < $signed(pblt_wstart_q[DATA_WIDTH-1:16])) || ($signed(pblt_arr_y0) > $signed(pblt_wend_q[DATA_WIDTH-1:16])));
  assign pblt_common_x0 = ($signed(pblt_arr_x0) > $signed(pblt_wstart_q[15:0]))
                        ? pblt_arr_x0 : pblt_wstart_q[15:0];
  assign pblt_common_y0 = ($signed(pblt_arr_y0) > $signed(pblt_wstart_q[DATA_WIDTH-1:16]))
                        ? pblt_arr_y0 : pblt_wstart_q[DATA_WIDTH-1:16];
  assign pblt_common_x1 = ($signed(pblt_arr_x1) < $signed(pblt_wend_q[15:0]))
                        ? pblt_arr_x1 : pblt_wend_q[15:0];
  assign pblt_common_y1 = ($signed(pblt_arr_y1) < $signed(pblt_wend_q[DATA_WIDTH-1:16]))
                        ? pblt_arr_y1 : pblt_wend_q[DATA_WIDTH-1:16];
  assign pblt_common_daddr = {
      pblt_vrev_q ? pblt_common_y1 : pblt_common_y0,
      pblt_hrev_q ? pblt_common_x1 : pblt_common_x0
  };
  assign pblt_common_dydx = {
      pblt_common_y1 - pblt_common_y0 + 16'd1,
      pblt_common_x1 - pblt_common_x0 + 16'd1
  };

  logic [DATA_WIDTH-1:0] pblt_src_conv, pblt_dst_conv;
  assign pblt_src_conv =
      (({{16{pblt_src_addr_q[DATA_WIDTH-1]}}, pblt_src_addr_q[DATA_WIDTH-1:16]} << (5'd31 - io_convsp[4:0]))
       + ({{16{pblt_src_addr_q[15]}}, pblt_src_addr_q[15:0]} << pix_xy_xsh)) + rf_rs3_data;
  assign pblt_dst_conv =
      (({{16{pblt_dst_addr_q[DATA_WIDTH-1]}}, pblt_dst_addr_q[DATA_WIDTH-1:16]} << (5'd31 - io_convdp[4:0]))
       + ({{16{pblt_dst_addr_q[15]}}, pblt_dst_addr_q[15:0]} << pix_xy_xsh)) + rf_rs3_data;

  logic [DATA_WIDTH-1:0] pblt_src_base, pblt_dst_base;
  logic [DATA_WIDTH-1:0] pblt_h_adjust;
  logic [DATA_WIDTH-1:0] pblt_src_v_adjust, pblt_dst_v_adjust;
  logic [DATA_WIDTH-1:0] pblt_src_corner, pblt_dst_corner;
  logic [DATA_WIDTH-1:0] pblt_src_row_step, pblt_dst_row_step;
  logic [DATA_WIDTH-1:0] pblt_src_access_addr, pblt_dst_access_addr;
  logic [DATA_WIDTH-1:0] pblt_dst_after_addr;

  logic [DATA_WIDTH-1:0] pblt_resume_src_x_offset_q;
  logic [DATA_WIDTH-1:0] pblt_resume_dst_x_offset_q;
  logic                  pblt_checkpoint_due;
  assign pblt_src_base = decoded.blt_src_xy ? pblt_src_conv
                                            : pblt_src_addr_q;
  assign pblt_dst_base = decoded.blt_dst_xy ? pblt_dst_conv
                                            : pblt_dst_addr_q;
  assign pblt_h_adjust = {{16{1'b0}}, pblt_dx_q} << pix_xy_xsh;
  assign pblt_src_v_adjust =
      {{16{1'b0}}, (pblt_empty ? 16'd0 : pblt_dy_q - 16'd1)}
      << (5'd31 - io_convsp[4:0]);
  assign pblt_dst_v_adjust =
      {{16{1'b0}}, (pblt_empty ? 16'd0 : pblt_dy_q - 16'd1)}
      << (5'd31 - io_convdp[4:0]);
  assign pblt_src_corner = pblt_src_base
                         + ((pblt_auto_corner_q && pblt_hrev_q)
                            ? pblt_h_adjust : 32'd0)
                         + ((pblt_auto_corner_q && pblt_vrev_q)
                            ? pblt_src_v_adjust : 32'd0);
  assign pblt_dst_corner = pblt_dst_base
                         + ((pblt_auto_corner_q && pblt_hrev_q)
                            ? pblt_h_adjust : 32'd0)
                         + ((pblt_auto_corner_q && pblt_vrev_q)
                            ? pblt_dst_v_adjust : 32'd0);
  assign pblt_src_row_step = pblt_vrev_q
                           ? (32'd0 - pblt_sptch_q) : pblt_sptch_q;
  assign pblt_dst_row_step = pblt_vrev_q
                           ? (32'd0 - pblt_dptch_q) : pblt_dptch_q;
  assign pblt_src_access_addr = pblt_hrev_q
                              ? pblt_src_addr_q - pblt_src_step
                              : pblt_src_addr_q;
  assign pblt_dst_access_addr = pblt_hrev_q
                              ? pblt_dst_addr_q - pblt_psize_ext
                              : pblt_dst_addr_q;
  assign pblt_dst_after_addr = pblt_dst_access_addr + pblt_psize_ext;

  assign pblt_checkpoint_due = !pblt_done
      && (pblt_row_end
          || (pblt_hrev_q ? (pblt_dst_access_addr[3:0] == 4'd0)
                           : (pblt_dst_after_addr[3:0] == 4'd0)));

  always_ff @(posedge clk) begin
    if (rst) begin
      pblt_sptch_q    <= '0;
      pblt_dptch_q    <= '0;
      pblt_dx_q       <= '0;
      pblt_dy_q       <= '0;
      pblt_src_addr_q <= '0;
      pblt_dst_addr_q <= '0;
      pblt_src_row_q  <= '0;
      pblt_dst_row_q  <= '0;
      pblt_src_result_q <= '0;
      pblt_dst_result_q <= '0;
      pblt_x_q        <= '0;
      pblt_y_q        <= '0;
      pblt_substep_q  <= 2'd0;
      pblt_dest_read_q <= 1'b0;
      pblt_hrev_q     <= 1'b0;
      pblt_vrev_q     <= 1'b0;
      pblt_auto_corner_q <= 1'b0;
      pblt_src_pix_q  <= '0;
      pblt_dst_pix_q  <= '0;
      pblt_color0_q   <= '0;
      pblt_color1_q   <= '0;
      pblt_dst_xy_raw_q <= '0;
      pblt_wstart_q   <= '0;
      pblt_wend_q     <= '0;
      pblt_win_en_q   <= 1'b0;
      pblt_w2_q       <= 1'b0;
      pblt_w1_q       <= 1'b0;
      pblt_preclip_changed_q <= 1'b0;
      pblt_w3_empty_q <= 1'b0;
      pblt_resume_src_x_offset_q <= '0;
      pblt_resume_dst_x_offset_q <= '0;
      pblt_array_inside_q <= 1'b0;
      pblt_clip_hit_q <= 1'b0;
      pblt_clip_x0_q <= '0;
      pblt_clip_y0_q <= '0;
      pblt_clip_dx_q <= '0;
      pblt_clip_dy_q <= '0;
      pblt_clip_left_q <= '0;
      pblt_clip_top_q <= '0;
      pblt_clip_src_default_q <= '0;
      pblt_clip_dst_default_q <= '0;
      pblt_clip_src_h_adjust_q <= '0;
      pblt_clip_dst_h_adjust_q <= '0;
      pblt_clip_src_v_adjust_q <= '0;
      pblt_clip_dst_v_adjust_q <= '0;
    end else begin

      if (state_q == CORE_EXECUTE && is_pblt) begin
        if (array_resume) begin

          pblt_src_addr_q <= rf_rs1_data;
          pblt_dst_addr_q <= rf_rs2_data;
          pblt_x_q <= rf_rs3_data[15:0];
          pblt_y_q <= rf_rs3_data[DATA_WIDTH-1:16];
        end else begin
          pblt_src_addr_q <= rf_rs1_data;
          pblt_src_row_q  <= rf_rs1_data;
          pblt_dst_addr_q <= rf_rs2_data;
          pblt_dst_row_q  <= rf_rs2_data;
          pblt_dst_xy_raw_q <= rf_rs2_data;
          pblt_dx_q       <= rf_rs3_data[15:0];
          pblt_dy_q       <= rf_rs3_data[DATA_WIDTH-1:16];
          pblt_x_q        <= 16'd0;
          pblt_y_q        <= 16'd0;
        end
        pblt_substep_q  <= 2'd0;
        pblt_hrev_q     <= !decoded.blt_binary
                         && io_control[CTRL_PBH_BIT];
        pblt_vrev_q     <= !decoded.blt_binary
                         && io_control[CTRL_PBV_BIT];
        pblt_auto_corner_q <= !decoded.blt_binary
                           && (decoded.blt_src_xy || decoded.blt_dst_xy);
        pblt_win_en_q   <= decoded.blt_dst_xy &&
                           (io_control[CTRL_W_HI:CTRL_W_LO] == 2'd3);
        pblt_w2_q       <= !array_resume && decoded.blt_dst_xy &&
                           (io_control[CTRL_W_HI:CTRL_W_LO] == 2'd2);
        pblt_w1_q       <= !array_resume && decoded.blt_dst_xy &&
                           (io_control[CTRL_W_HI:CTRL_W_LO] == 2'd1);
        pblt_dest_read_q <= pixel_dest_read_required;
        pblt_preclip_changed_q <= 1'b0;
        pblt_w3_empty_q <= 1'b0;
      end
      if (state_q == CORE_ARRAY_RESUME1 && is_pblt) begin

        pblt_sptch_q <= rf_rs1_data;
        pblt_dptch_q <= rf_rs2_data;
        pblt_dx_q    <= rf_rs3_data[15:0];
        pblt_dy_q    <= rf_rs3_data[DATA_WIDTH-1:16];
        if (pblt_hrev_q) begin
          pblt_src_addr_q <= pblt_src_addr_q + pblt_psize_ext;
          pblt_dst_addr_q <= pblt_dst_addr_q + pblt_psize_ext;
        end
        pblt_resume_src_x_offset_q <= decoded.blt_binary
            ? {{16{1'b0}}, pblt_x_q}
            : ({{16{1'b0}}, pblt_x_q} << pix_xy_xsh);
        pblt_resume_dst_x_offset_q <=
            {{16{1'b0}}, pblt_x_q} << pix_xy_xsh;
      end
      if (state_q == CORE_ARRAY_RESUME2 && is_pblt) begin

        pblt_src_result_q  <= rf_rs1_data;
        pblt_dst_result_q  <= rf_rs2_data;
        pblt_dst_xy_raw_q  <= rf_rs3_data;
        pblt_src_row_q <= pblt_hrev_q
            ? pblt_src_addr_q + pblt_resume_src_x_offset_q
            : pblt_src_addr_q - pblt_resume_src_x_offset_q;
        pblt_dst_row_q <= pblt_hrev_q
            ? pblt_dst_addr_q + pblt_resume_dst_x_offset_q
            : pblt_dst_addr_q - pblt_resume_dst_x_offset_q;
      end
      if (state_q == CORE_ARRAY_RESUME3 && is_pblt) begin

        pblt_wstart_q <= rf_rs1_data;
        pblt_wend_q   <= rf_rs2_data;
        pblt_preclip_changed_q <= pblt_win_en_q
                               && (rf_rs3_data != {pblt_dy_q, pblt_dx_q});
      end
      if (state_q == CORE_ARRAY_RESUME4 && is_pblt) begin

        pblt_color0_q <= rf_rs1_data;
        pblt_color1_q <= rf_rs2_data;
        pblt_substep_q <= 2'd0;
      end

      if (state_q == CORE_PBLT_SETUP_WIN) begin
        pblt_wstart_q <= rf_rs1_data;
        pblt_wend_q   <= rf_rs2_data;
      end
      if (state_q == CORE_PBLT_WIN_EVAL) begin

        pblt_array_inside_q <= pblt_array_inside;
        pblt_clip_hit_q     <= pblt_clip_hit;
        pblt_clip_x0_q      <= pblt_clip_x0;
        pblt_clip_y0_q      <= pblt_clip_y0;
        pblt_clip_dx_q      <= pblt_clip_dx;
        pblt_clip_dy_q      <= pblt_clip_dy;
        pblt_clip_left_q    <= pblt_clip_left;
        pblt_clip_top_q     <= pblt_clip_top;
      end
      if (state_q == CORE_PBLT_WIN_OFFSETS) begin

        pblt_clip_src_default_q  <= pblt_clip_src_default;
        pblt_clip_dst_default_q  <= pblt_clip_dst_default;
        pblt_clip_src_h_adjust_q <= pblt_clip_src_h_adjust;
        pblt_clip_dst_h_adjust_q <= pblt_clip_dst_h_adjust;
        pblt_clip_src_v_adjust_q <= pblt_clip_src_v_adjust;
        pblt_clip_dst_v_adjust_q <= pblt_clip_dst_v_adjust;
        if (pblt_win_en_q) begin
          pblt_src_result_q <= pblt_original_src_result;
          pblt_dst_result_q <= pblt_original_dst_result;
        end
      end

      if (state_q == CORE_PBLT_WIN_APPLY) begin
        if (pblt_win_en_q) begin
          pblt_preclip_changed_q <= !pblt_array_inside_q;
          pblt_w3_empty_q        <= !pblt_clip_hit_q;
          if (pblt_clip_hit_q) begin
            pblt_dst_xy_raw_q <= {pblt_clip_y0_q, pblt_clip_x0_q};
            pblt_dx_q         <= pblt_clip_dx_q;
            pblt_dy_q         <= pblt_clip_dy_q;
            pblt_src_addr_q   <= pblt_clip_src_corner;
            pblt_src_row_q    <= pblt_clip_src_corner;
            pblt_dst_addr_q   <= pblt_clip_dst_corner;
            pblt_dst_row_q    <= pblt_clip_dst_corner;
          end
        end
      end

      if (state_q == CORE_PBLT_SETUP) begin
        pblt_sptch_q <= rf_rs1_data;
        pblt_dptch_q <= rf_rs2_data;
        pblt_src_addr_q   <= pblt_src_corner;
        pblt_src_row_q    <= pblt_src_corner;
        pblt_dst_addr_q   <= pblt_dst_corner;
        pblt_dst_row_q    <= pblt_dst_corner;

        pblt_src_result_q <= pblt_src_base;
        pblt_dst_result_q <= pblt_dst_base;
      end

      if (state_q == CORE_PBLT_SETUP2) begin
        pblt_color0_q <= rf_rs1_data;
        pblt_color1_q <= rf_rs2_data;
      end

      if (state_q == CORE_PBLT && mem_ack) begin
        if (pblt_substep_q == 2'd0) begin
          pblt_src_pix_q <= mem_rdata_eff;
          pblt_substep_q <= pblt_dest_read_q ? 2'd1 : 2'd2;
        end else if (pblt_substep_q == 2'd1) begin
          pblt_dst_pix_q <= mem_rdata_eff;
          pblt_substep_q <= 2'd2;
        end else begin

          pblt_substep_q  <= 2'd0;
          if (pblt_row_end) begin
            pblt_src_row_q    <= pblt_src_row_q + pblt_src_row_step;
            pblt_dst_row_q    <= pblt_dst_row_q + pblt_dst_row_step;
            pblt_src_addr_q   <= pblt_src_row_q + pblt_src_row_step;
            pblt_dst_addr_q   <= pblt_dst_row_q + pblt_dst_row_step;
            if (!pblt_win_en_q) begin
              pblt_src_result_q <= pblt_src_result_q + pblt_sptch_q;
              pblt_dst_result_q <= pblt_dst_result_q + pblt_dptch_q;
            end
            if (!pblt_done) begin
              pblt_y_q <= pblt_y_q + 16'd1;
              pblt_x_q <= 16'd0;
            end
          end else if (!pblt_done) begin
            pblt_src_addr_q <= pblt_hrev_q
                             ? pblt_src_addr_q - pblt_src_step
                             : pblt_src_addr_q + pblt_src_step;
            pblt_dst_addr_q <= pblt_hrev_q
                             ? pblt_dst_addr_q - pblt_psize_ext
                             : pblt_dst_addr_q + pblt_psize_ext;
            pblt_x_q        <= pblt_x_q + 16'd1;
          end
        end
      end
    end
  end

  logic [DATA_WIDTH-1:0] drav_rd_q, drav_rs_q, drav_linear_q, drav_dest_q;
  logic [DATA_WIDTH-1:0] drav_color_q;
  logic                  drav_substep_q;
  logic                  drav_dest_read_q;

  logic [1:0]            drav_w_q;
  logic                  drav_inside_q;
  logic                  drav_in_window;
  assign drav_in_window =
        ($signed(drav_rd_q[15:0]) >= $signed(rf_rs1_data[15:0])) && ($signed(drav_rd_q[15:0]) <= $signed(rf_rs2_data[15:0]))
     && ($signed(drav_rd_q[DATA_WIDTH-1:16]) >= $signed(rf_rs1_data[DATA_WIDTH-1:16]))
     && ($signed(drav_rd_q[DATA_WIDTH-1:16]) <= $signed(rf_rs2_data[DATA_WIDTH-1:16]));
  logic [DATA_WIDTH-1:0] drav_pixel_mask, drav_pmask_field;
  logic [DATA_WIDTH-1:0] drav_advance;
  assign drav_pixel_mask  = (32'd1 << io_psize[FIELD_SIZE_WIDTH-1:0]) - 32'd1;
  assign drav_pmask_field = aligned_pmask(pixel_plane_mask_q, drav_linear_q,
                                          drav_pixel_mask);

  assign drav_advance = {drav_rd_q[DATA_WIDTH-1:16] + drav_rs_q[DATA_WIDTH-1:16],
                         drav_rd_q[15:0]            + drav_rs_q[15:0]};

  always_ff @(posedge clk) begin
    if (rst) begin
      drav_rd_q      <= '0;
      drav_rs_q      <= '0;
      drav_linear_q  <= '0;
      drav_dest_q    <= '0;
      drav_color_q   <= '0;
      drav_substep_q <= 1'b0;
      drav_dest_read_q <= 1'b0;
      drav_w_q       <= 2'd0;
      drav_inside_q  <= 1'b0;
    end else begin
      if (state_q == CORE_EXECUTE && is_drav) begin
        drav_rd_q      <= rf_rs2_data;
        drav_rs_q      <= rf_rs1_data;
        drav_linear_q  <= pix_xy_dst_linear;
        drav_substep_q <= !pixel_dest_read_required;
        drav_dest_read_q <= pixel_dest_read_required;
        drav_w_q       <= io_control[CTRL_W_HI:CTRL_W_LO];
      end

      if (state_q == CORE_DRAV_SETUP_WIN) begin
        drav_inside_q <= drav_in_window;
        drav_color_q  <= rf_rs3_data;
      end
      if (state_q == CORE_DRAV && mem_ack) begin
        if (!drav_substep_q) begin
          drav_dest_q    <= mem_rdata_eff;
          drav_substep_q <= 1'b1;
        end else begin
          drav_substep_q <= !drav_dest_read_q;
        end
      end
    end
  end

  logic [DATA_WIDTH-1:0] line_d_q, line_count_q, line_inc1_q, line_inc2_q;
  logic [DATA_WIDTH-1:0] line_offset_q, line_daddr_q, line_color_q, line_dest_q;
  logic [15:0]           line_b_q, line_a_q;
  logic                  line_substep_q;
  logic                  line_dest_read_q;

  logic [DATA_WIDTH-1:0] line_linear;
  assign line_linear =
      (({{16{line_daddr_q[DATA_WIDTH-1]}}, line_daddr_q[DATA_WIDTH-1:16]} << (5'd31 - io_convdp[4:0]))
       + ({{16{line_daddr_q[15]}}, line_daddr_q[15:0]} << pix_xy_xsh)) + line_offset_q;

  logic [DATA_WIDTH-1:0] line_pixel_mask, line_pmask_field;
  assign line_pixel_mask  = (32'd1 << io_psize[FIELD_SIZE_WIDTH-1:0]) - 32'd1;
  assign line_pmask_field = aligned_pmask(pixel_plane_mask_q, line_linear,
                                          line_pixel_mask);

  logic [DATA_WIDTH-1:0] line_wstart_q, line_wend_q;
  logic                  line_last_inside_q;
  logic                  line_aborted_q;
  logic [1:0]            line_w_mode;
  logic                  line_win_en;
  logic                  line_in_window, line_draw_pixel, line_clip_out, line_abort;
  assign line_w_mode    = io_control[CTRL_W_HI:CTRL_W_LO];
  assign line_win_en    = (line_w_mode != 2'd0);
  assign line_in_window =
        ($signed(line_daddr_q[15:0]) >= $signed(line_wstart_q[15:0])) && ($signed(line_daddr_q[15:0]) <= $signed(line_wend_q[15:0]))
     && ($signed(line_daddr_q[DATA_WIDTH-1:16]) >= $signed(line_wstart_q[DATA_WIDTH-1:16]))
     && ($signed(line_daddr_q[DATA_WIDTH-1:16]) <= $signed(line_wend_q[DATA_WIDTH-1:16]));

  assign line_draw_pixel = (line_w_mode == 2'd1) ? !line_in_window : line_in_window;
  assign line_clip_out   = line_win_en && !line_draw_pixel;
  assign line_abort      = (line_w_mode == 2'd1 &&  line_in_window)
                         || (line_w_mode == 2'd2 && !line_in_window);

  logic        line_branch;
  logic [DATA_WIDTH-1:0] line_2b, line_2a, line_d_next, line_daddr_next, line_count_next;
  assign line_branch = instr_word_q[7] ? !line_d_q[DATA_WIDTH-1]
                                       : (!line_d_q[DATA_WIDTH-1] && (line_d_q != '0));
  assign line_2b = {16'b0, line_b_q} << 1;
  assign line_2a = {16'b0, line_a_q} << 1;
  assign line_d_next = line_branch ? (line_d_q + line_2b - line_2a)
                                   : (line_d_q + line_2b);
  assign line_daddr_next = line_branch
      ? {line_daddr_q[DATA_WIDTH-1:16] + line_inc1_q[DATA_WIDTH-1:16],
         line_daddr_q[15:0]            + line_inc1_q[15:0]}
      : {line_daddr_q[DATA_WIDTH-1:16] + line_inc2_q[DATA_WIDTH-1:16],
         line_daddr_q[15:0]            + line_inc2_q[15:0]};
  assign line_count_next = line_count_q - 32'd1;

  always_ff @(posedge clk) begin
    if (rst) begin
      line_d_q       <= '0;
      line_count_q   <= '0;
      line_inc1_q    <= '0;
      line_inc2_q    <= '0;
      line_offset_q  <= '0;
      line_daddr_q   <= '0;
      line_color_q   <= '0;
      line_dest_q    <= '0;
      line_b_q       <= '0;
      line_a_q       <= '0;
      line_substep_q <= 1'b0;
      line_dest_read_q <= 1'b0;
      line_wstart_q  <= '0;
      line_wend_q    <= '0;
      line_last_inside_q <= 1'b0;
      line_aborted_q <= 1'b0;
    end else begin

      if (state_q == CORE_EXECUTE && is_line) line_aborted_q <= 1'b0;
      if (state_q == CORE_LINE_SETUP_WIN) begin
        line_wstart_q <= rf_rs1_data;
        line_wend_q   <= rf_rs2_data;
      end
      if (state_q == CORE_LINE_SETUP1) begin
        line_d_q     <= rf_rs1_data;
        line_b_q     <= rf_rs2_data[DATA_WIDTH-1:16];
        line_a_q     <= rf_rs2_data[15:0];
        line_count_q <= rf_rs3_data;
      end
      if (state_q == CORE_LINE_SETUP2) begin
        line_inc1_q   <= rf_rs1_data;
        line_inc2_q   <= rf_rs2_data;
        line_offset_q <= rf_rs3_data;
      end
      if (state_q == CORE_LINE_SETUP3) begin
        line_daddr_q   <= rf_rs1_data;
        line_color_q   <= rf_rs2_data;
        line_substep_q <= !(pixel_dest_read_required || line_win_en);
        line_dest_read_q <= pixel_dest_read_required || line_win_en;
      end
      if (state_q == CORE_LINE_DRAW && mem_ack) begin
        if (!line_substep_q) begin
          line_dest_q <= mem_rdata_eff;
          line_substep_q <= 1'b1;
        end else begin
          line_substep_q <= !line_dest_read_q;

          line_last_inside_q <= line_in_window;
          if (line_abort) line_aborted_q <= 1'b1;
          line_d_q     <= line_d_next;
          line_daddr_q <= line_daddr_next;
          line_count_q <= line_count_next;
        end
      end
    end
  end

  logic [DATA_WIDTH-1:0] mm_rp_q;
  logic [15:0]           mm_mask_q;
  logic [3:0]            mm_mask_idx;
  logic [3:0]            mm_iter_idx;
  logic                  mm_mask_will_be_empty;
  logic                  is_mmtm, is_mmfm, is_mm;

  assign is_mmtm = (decoded.iclass == INSTR_MMTM);
  assign is_mmfm = (decoded.iclass == INSTR_MMFM);
  assign is_mm   = is_mmtm || is_mmfm;

  always_comb begin
    mm_mask_idx = 4'd0;

    for (int i = 0; i < 16; i++) begin
      if (mm_mask_q[i]) mm_mask_idx = i[3:0];
    end
    mm_iter_idx = is_mmfm ? mm_mask_idx : (4'd15 - mm_mask_idx);
  end

  assign mm_mask_will_be_empty =
      ((mm_mask_q & ~(16'd1 << mm_mask_idx)) == 16'd0);

  always_ff @(posedge clk) begin
    if (rst) begin
      mm_rp_q   <= '0;
      mm_mask_q <= '0;
    end else if (state_q == CORE_EXECUTE
              && state_d == CORE_MEMORY
              && is_mm) begin

      mm_rp_q   <= is_mmtm ? (rf_rs2_data - WORD_BIT_SIZE) : rf_rs2_data;
      mm_mask_q <= imm_lo_q;
    end else if (state_q == CORE_MEMORY
              && is_mm
              && mem_ack) begin
      mm_mask_q[mm_mask_idx] <= 1'b0;
      if (is_mmfm) begin

        mm_rp_q <= mm_rp_q + WORD_BIT_SIZE;
      end else if (!mm_mask_will_be_empty) begin

        mm_rp_q <= mm_rp_q - WORD_BIT_SIZE;
      end
    end
  end

  always_ff @(posedge clk) begin
    if (rst) begin
      imm_lo_q <= '0;
      imm_hi_q <= '0;
      imm_ext_lo_q <= '0;
      imm_ext_hi_q <= '0;
    end else begin
      if (state_q == CORE_FETCH_IMM_LO && mem_ack) begin
        imm_lo_q <= mem_rdata_eff[INSTR_WORD_WIDTH-1:0];
      end
      if (state_q == CORE_FETCH_IMM_HI && mem_ack) begin
        imm_hi_q <= mem_rdata_eff[INSTR_WORD_WIDTH-1:0];
      end
      if (state_q == CORE_FETCH_IMM_EXT_LO && mem_ack) begin
        imm_ext_lo_q <= mem_rdata_eff[INSTR_WORD_WIDTH-1:0];
      end
      if (state_q == CORE_FETCH_IMM_EXT_HI && mem_ack) begin
        imm_ext_hi_q <= mem_rdata_eff[INSTR_WORD_WIDTH-1:0];
      end
    end
  end

  reg_file_t              rf_rs1_file;
  reg_idx_t               rf_rs1_idx;
  logic [DATA_WIDTH-1:0]  rf_rs1_data;
  reg_file_t              rf_rs2_file;
  reg_idx_t               rf_rs2_idx;
  logic [DATA_WIDTH-1:0]  rf_rs2_data;
  reg_file_t              rf_rs3_file;
  reg_idx_t               rf_rs3_idx;
  logic [DATA_WIDTH-1:0]  rf_rs3_data;
  logic                   rf_wr_en;
  reg_file_t              rf_wr_file;
  reg_idx_t               rf_wr_idx;
  logic [DATA_WIDTH-1:0]  rf_wr_data;
  logic [DATA_WIDTH-1:0]  rf_sp;
  logic                   div_suppress_wb;

  alu_op_t                alu_op;
  logic [DATA_WIDTH-1:0]  alu_a;
  logic [DATA_WIDTH-1:0]  alu_b;
  logic                   alu_cin;
  logic [DATA_WIDTH-1:0]  alu_result;
  alu_flags_t             alu_flags;

  logic                   st_flag_update_en;
  logic                   st_write_en;
  logic [DATA_WIDTH-1:0]  st_write_data;
  logic [DATA_WIDTH-1:0]  st_value;
  logic                   st_n, st_c, st_z, st_v;

  logic [DATA_WIDTH-1:0]  shifter_result;
  alu_flags_t             shifter_flags;

  logic [DATA_WIDTH-1:0] imm32;
  always_comb begin
    if (decoded.needs_imm32 || decoded.needs_imm64) begin
      imm32 = {imm_hi_q, imm_lo_q};
    end else if (decoded.imm_sign_extend) begin
      imm32 = {{(DATA_WIDTH-INSTR_WORD_WIDTH){imm_lo_q[INSTR_WORD_WIDTH-1]}}, imm_lo_q};
    end else begin
      imm32 = {{(DATA_WIDTH-INSTR_WORD_WIDTH){1'b0}}, imm_lo_q};
    end
  end

  logic is_fill, fill_is_xy, is_pblt;
  assign is_fill    = (decoded.iclass == INSTR_FILL_L) || (decoded.iclass == INSTR_FILL_XY);
  assign fill_is_xy = (decoded.iclass == INSTR_FILL_XY);

  assign is_pblt    = (decoded.iclass == INSTR_PIXBLT_LL);
  assign array_resume = (is_fill || is_pblt) && st_value[ST_PBX_BIT];

  logic is_drav;
  assign is_drav    = (decoded.iclass == INSTR_DRAV);

  logic is_line;
  assign is_line    = (decoded.iclass == INSTR_LINE);
  logic is_emu;
  assign is_emu     = (decoded.iclass == INSTR_EMU);
  logic line_rd_b;
  assign line_rd_b  = is_line && ((state_q == CORE_LINE_SETUP1)
                               || (state_q == CORE_LINE_SETUP2)
                               || (state_q == CORE_LINE_SETUP3)
                               || (state_q == CORE_LINE_SETUP_WIN));

  assign rf_rs1_file = line_rd_b ? REG_FILE_B
                     : (state_q == CORE_PIXT_SETUP_WIN) ? REG_FILE_B
                     : (is_drav && ((state_q == CORE_DRAV) || (state_q == CORE_DRAV_SETUP_WIN))) ? REG_FILE_B
                     : (is_fill || is_pblt) ? REG_FILE_B
                     : (decoded.iclass == INSTR_MOVE_RR) ? decoded.rs_file
                     : decoded.rd_file;

  assign rf_rs1_idx  = ((is_fill || is_pblt) && array_resume)
                     ? ((state_q == CORE_ARRAY_RESUME1) ? B_SPTCH_IDX
                      : (state_q == CORE_ARRAY_RESUME2) ? reg_idx_t'(12)
                      : (state_q == CORE_ARRAY_RESUME3) ? CPW_WSTART_IDX
                      : (state_q == CORE_ARRAY_RESUME4) ? B_COLOR0_IDX
                                                       : B_SADDR_IDX)
                     : is_fill ? ((state_q == CORE_FILL_SETUP_WIN) ? CPW_WSTART_IDX
                                : (state_q == CORE_FILL_SETUP) ? B_COLOR1_IDX : B_DADDR_IDX)
                     : is_pblt ? ((state_q == CORE_PBLT_SETUP_WIN) ? CPW_WSTART_IDX
                                : (state_q == CORE_PBLT_SETUP2) ? B_COLOR0_IDX
                                : (state_q == CORE_PBLT_SETUP)  ? B_SPTCH_IDX : B_SADDR_IDX)
                     : (state_q == CORE_MEMORY && is_mmtm) ? mm_iter_idx
                     : (is_drav && (state_q == CORE_DRAV_SETUP_WIN)) ? CPW_WSTART_IDX
                     : (is_drav && (state_q == CORE_DRAV)) ? B_COLOR1_IDX
                     : (is_line && (state_q == CORE_LINE_SETUP1)) ? B_SADDR_IDX
                     : (is_line && (state_q == CORE_LINE_SETUP2)) ? B_INC1_IDX
                     : (is_line && (state_q == CORE_LINE_SETUP3)) ? B_DADDR_IDX
                     : (is_line && (state_q == CORE_LINE_SETUP_WIN)) ? CPW_WSTART_IDX
                     : (state_q == CORE_PIXT_SETUP_WIN) ? CPW_WSTART_IDX
                     : decoded.rs_idx;

  assign rf_rs2_file = (line_rd_b || is_fill || is_pblt || (decoded.iclass == INSTR_CPW)
                        || (state_q == CORE_PIXT_SETUP_WIN)
                        || (is_drav && (state_q == CORE_DRAV_SETUP_WIN)))
                     ? REG_FILE_B : decoded.rd_file;
  assign rf_rs2_idx  = ((is_fill || is_pblt) && array_resume)
                     ? ((state_q == CORE_ARRAY_RESUME1) ? B_DPTCH_IDX
                      : (state_q == CORE_ARRAY_RESUME2) ? reg_idx_t'(13)
                      : (state_q == CORE_ARRAY_RESUME3) ? CPW_WEND_IDX
                      : (state_q == CORE_ARRAY_RESUME4) ? B_COLOR1_IDX
                                                       : B_DADDR_IDX)
                     : is_fill ? ((state_q == CORE_FILL_SETUP_WIN) ? CPW_WEND_IDX : B_DPTCH_IDX)
                     : is_pblt ? ((state_q == CORE_PBLT_SETUP_WIN) ? CPW_WEND_IDX
                                : (state_q == CORE_PBLT_SETUP2) ? B_COLOR1_IDX
                                : (state_q == CORE_PBLT_SETUP)  ? B_DPTCH_IDX : B_DADDR_IDX)
                     : (is_drav && (state_q == CORE_DRAV_SETUP_WIN)) ? CPW_WEND_IDX
                     : (is_line && (state_q == CORE_LINE_SETUP1)) ? B_DYDX_IDX
                     : (is_line && (state_q == CORE_LINE_SETUP2)) ? B_INC2_IDX
                     : (is_line && (state_q == CORE_LINE_SETUP3)) ? B_COLOR1_IDX
                     : (is_line && (state_q == CORE_LINE_SETUP_WIN)) ? CPW_WEND_IDX
                     : (state_q == CORE_PIXT_SETUP_WIN) ? CPW_WEND_IDX
                     : (decoded.iclass == INSTR_CPW) ? CPW_WSTART_IDX : decoded.rd_idx;

  assign rf_rs3_file = ((decoded.iclass == INSTR_DIVU) || (decoded.iclass == INSTR_DIVS))
                     ? decoded.rd_file : REG_FILE_B;
  assign rf_rs3_idx  = ((decoded.iclass == INSTR_DIVU) || (decoded.iclass == INSTR_DIVS))
                     ? (decoded.rd_idx + 4'd1)
                     : (is_drav && (state_q == CORE_DRAV_SETUP_WIN))
                     ? B_COLOR1_IDX
                     : ((is_fill || is_pblt) && array_resume)
                     ? ((state_q == CORE_ARRAY_RESUME1) ? reg_idx_t'(11)
                      : (state_q == CORE_ARRAY_RESUME2) ? reg_idx_t'(14)
                      : (state_q == CORE_ARRAY_RESUME3) ? B_DYDX_IDX
                                                       : B_COUNT_IDX)
                     : is_fill ? ((state_q == CORE_FILL_SETUP) ? B_OFFSET_IDX : B_DYDX_IDX)
                     : is_pblt ? ((state_q == CORE_PBLT_SETUP) ? B_OFFSET_IDX : B_DYDX_IDX)
                     : (is_line && (state_q == CORE_LINE_SETUP1)) ? B_COUNT_IDX
                     : (is_line && (state_q == CORE_LINE_SETUP2)) ? B_OFFSET_IDX
                     : ((decoded.iclass == INSTR_CVXYL) || decoded.xy_addr || is_drav) ? B_OFFSET_IDX
                     : CPW_WEND_IDX;

  logic dsj_precondition;
  always_comb begin
    unique case (decoded.iclass)
      INSTR_DSJ,
      INSTR_DSJS:   dsj_precondition = 1'b1;
      INSTR_DSJEQ:  dsj_precondition = st_z;
      INSTR_DSJNE:  dsj_precondition = !st_z;
      default:      dsj_precondition = 1'b1;
    endcase
  end

  logic dsj_rd_nonzero;
  assign dsj_rd_nonzero = (alu_result != '0);

  logic mmfm_pop_wr;
  assign mmfm_pop_wr = (state_q == CORE_MEMORY) && is_mmfm && mem_ack;

  logic                  is_mv_store, is_mv_load;
  logic                  mv_postinc, mv_predec, mv_incdec;
  logic [DATA_WIDTH-1:0] mv_ptr, mv_addr, mv_ptr_new;
  logic [DATA_WIDTH-1:0] mv_addr_q, mv_store_data_q;
  logic                  mv_load_ptr_wr;
  assign is_mv_store = (decoded.iclass == INSTR_MOVE_FIELD_STORE);
  assign is_mv_load  = (decoded.iclass == INSTR_MOVE_FIELD_LOAD);
  assign mv_postinc  = (decoded.move_mode == MV_ADDR_POSTINC);
  assign mv_predec   = (decoded.move_mode == MV_ADDR_PREDEC);
  assign mv_incdec   = mv_postinc || mv_predec;
  assign mv_ptr      = is_mv_store ? rf_rs2_data : rf_rs1_data;
  assign mv_load_ptr_wr = (state_q == CORE_MEMORY) && is_mv_load
                       && mv_incdec && mem_ack;

  logic [4:0]            mv_fs_raw;
  logic [FIELD_SIZE_WIDTH-1:0] mv_fs;
  logic                  mv_fe;
  logic [DATA_WIDTH-1:0] mv_fs_ext;
  logic [DATA_WIDTH-1:0] mv_fmask;
  logic [DATA_WIDTH-1:0] mv_read_data;
  logic [DATA_WIDTH-1:0] mv_load_data;
  logic [4:0]            mv_sign_bit_idx;
  assign mv_fs_raw = instr_word_q[9] ? st_value[ST_FS1_HI:ST_FS1_LO]
                                     : st_value[ST_FS0_HI:ST_FS0_LO];

  assign mv_fs     = decoded.force_byte   ? FIELD_SIZE_WIDTH'(8)
                   : decoded.force_pixel  ? io_psize[FIELD_SIZE_WIDTH-1:0]
                   : (mv_fs_raw == 5'd0)  ? FIELD_SIZE_WIDTH'(DATA_WIDTH)
                                          : {1'b0, mv_fs_raw};
  assign mv_fe     = decoded.force_byte   ? 1'b1
                   : decoded.force_pixel  ? 1'b0
                   : (instr_word_q[9] ? st_value[ST_FE1_BIT] : st_value[ST_FE0_BIT]);
  assign mv_fs_ext = DATA_WIDTH'(mv_fs);
  assign mv_fmask  = (mv_fs >= FIELD_SIZE_WIDTH'(DATA_WIDTH))
                   ? '1 : ((32'd1 << mv_fs) - 32'd1);
  assign mv_read_data = (decoded.force_pixel && is_mv_load)
                      ? (mem_rdata_eff
                         & ~aligned_pmask(io_pmask, mv_addr_q, mv_fmask))
                      : mem_rdata_eff;

  assign mv_sign_bit_idx = mv_fs[4:0] - 5'd1;
  always_comb begin
    if (mv_fs >= FIELD_SIZE_WIDTH'(DATA_WIDTH)) begin
      mv_load_data = mv_read_data;
    end else if (mv_fe && mv_read_data[mv_sign_bit_idx]) begin
      mv_load_data = mv_read_data | ~mv_fmask;
    end else begin
      mv_load_data = mv_read_data & mv_fmask;
    end
  end

  logic                  pixt_rmw, pixt_m2m, pixt_m2m_rmw;
  logic [DATA_WIDTH-1:0] pixt_source_pixel;
  logic [DATA_WIDTH-1:0] pixt_source_pmask_field;
  logic [DATA_WIDTH-1:0] pixt_dest_address, pixt_pmask_field;
  logic [DATA_WIDTH-1:0] pix_dest_q;

  assign pixt_rmw         = decoded.force_pixel && is_mv_store
                          && (pixel_dest_read_required || pixt_xy_win);
  assign pixt_m2m         = decoded.force_pixel
                          && (decoded.iclass == INSTR_MOVE_FIELD_M2M);
  assign pixt_m2m_rmw     = pixt_m2m && pixel_dest_read_required;
  assign pixt_dest_address = pixt_m2m ? m2m_dst_addr_q : mv_addr_q;
  assign pixt_source_pmask_field =
      aligned_pmask(pixel_plane_mask_q, m2m_src_addr_q, mv_fmask);
  assign pixt_pmask_field =
      aligned_pmask(pixel_plane_mask_q, pixt_dest_address, mv_fmask);
  assign pixt_source_pixel = pixt_m2m
                           ? (move_data_q & ~pixt_source_pmask_field)
                           : mv_store_data_q;
  always_comb begin
    pixel_ppop_src   = pixt_source_pixel;
    pixel_ppop_raw_dest = pix_dest_q;
    pixel_ppop_pmask = pixt_pmask_field;
    pixel_ppop_fmask = pixel_size_mask_q;
    pixel_ppop_inhibit = pixt_clip_out;
    if (is_fill) begin
      pixel_ppop_src = aligned_color(fill_color_q, fill_addr_q,
                                     pixel_size_mask_q);
      pixel_ppop_raw_dest = fill_dest_q;
      pixel_ppop_pmask = fill_pmask_field;
      pixel_ppop_inhibit = fill_clip_out;
    end else if (is_pblt) begin
      pixel_ppop_src   = pblt_src_eff;
      pixel_ppop_raw_dest = pblt_dst_pix_q;
      pixel_ppop_pmask = pblt_pmask_field;
      pixel_ppop_inhibit = pblt_clip_out;
    end else if (is_drav) begin
      pixel_ppop_src = aligned_color(drav_color_q, drav_linear_q,
                                     pixel_size_mask_q);
      pixel_ppop_raw_dest = drav_dest_q;
      pixel_ppop_pmask = drav_pmask_field;
      pixel_ppop_inhibit = 1'b0;
    end else if (is_line) begin
      pixel_ppop_src = aligned_color(line_color_q, line_linear,
                                     pixel_size_mask_q);
      pixel_ppop_raw_dest = line_dest_q;
      pixel_ppop_pmask = line_pmask_field;
      pixel_ppop_inhibit = line_clip_out;
    end
    pixel_ppop_dest = pixel_ppop_raw_dest & ~pixel_ppop_pmask;
  end
  assign pixel_ppop_result =
      ppop_apply(pixel_ppop_src, pixel_ppop_dest,
                 pixel_ppop_code_q, pixel_ppop_fmask);

  assign pixel_ppop_transp = pixel_transp_en_q
      && ((pixel_ppop_result & ~pixel_ppop_pmask
           & pixel_ppop_fmask) == '0);
  assign pixel_ppop_merged = (pixel_ppop_transp || pixel_ppop_inhibit)
      ? pixel_ppop_raw_dest
      : ((pixel_ppop_result & ~pixel_ppop_pmask)
         | (pixel_ppop_raw_dest & pixel_ppop_pmask));

  always_ff @(posedge clk) begin
    if (rst) begin
      pixel_size_mask_q  <= '0;
      pixel_plane_mask_q <= '0;
      pixel_ppop_code_q  <= '0;
      pixel_transp_en_q  <= 1'b0;
    end else if (state_q == CORE_EXECUTE) begin
      pixel_size_mask_q  <= (32'd1 << io_psize[FIELD_SIZE_WIDTH-1:0])
                          - 32'd1;
      pixel_plane_mask_q <= io_pmask;
      pixel_ppop_code_q  <= io_control[CTRL_PPOP_HI:CTRL_PPOP_LO];
      pixel_transp_en_q  <= io_control[CTRL_T_BIT];
    end
  end

  logic                  pixt_xy_win, pixt_xy_m2m;
  logic [DATA_WIDTH-1:0] pixt_wstart_q, pixt_wend_q;
  logic [DATA_WIDTH-1:0] pixt_point_q;
  logic                  pixt_inside_q;
  logic                  pixt_in_window, pixt_in_window_live, pixt_clip_out;
  assign pixt_xy_m2m = pixt_m2m && decoded.xy_addr;
  assign pixt_xy_win  = decoded.xy_addr
                     && ((decoded.force_pixel && is_mv_store) || pixt_xy_m2m)
                     && (io_control[CTRL_W_HI:CTRL_W_LO] != 2'd0);
  assign pixt_in_window =
        ($signed(pixt_point_q[15:0]) >= $signed(pixt_wstart_q[15:0]))
     && ($signed(pixt_point_q[15:0]) <= $signed(pixt_wend_q[15:0]))
     && ($signed(pixt_point_q[DATA_WIDTH-1:16]) >= $signed(pixt_wstart_q[DATA_WIDTH-1:16]))
     && ($signed(pixt_point_q[DATA_WIDTH-1:16]) <= $signed(pixt_wend_q[DATA_WIDTH-1:16]));
  assign pixt_in_window_live =
        ($signed(pixt_point_q[15:0]) >= $signed(rf_rs1_data[15:0]))
     && ($signed(pixt_point_q[15:0]) <= $signed(rf_rs2_data[15:0]))
     && ($signed(pixt_point_q[DATA_WIDTH-1:16]) >= $signed(rf_rs1_data[DATA_WIDTH-1:16]))
     && ($signed(pixt_point_q[DATA_WIDTH-1:16]) <= $signed(rf_rs2_data[DATA_WIDTH-1:16]));

  assign pixt_clip_out = pixt_xy_win &&
                         ((io_control[CTRL_W_HI:CTRL_W_LO] == 2'd1) || !pixt_in_window);
  always_ff @(posedge clk) begin
    if (rst) begin
      pixt_wstart_q <= '0;
      pixt_wend_q   <= '0;
      pixt_point_q  <= '0;
      pixt_inside_q <= 1'b0;
    end else begin
      if ((state_q == CORE_EXECUTE) && pixt_xy_win)
        pixt_point_q <= rf_rs2_data;
      if (state_q == CORE_PIXT_SETUP_WIN) begin
        pixt_wstart_q <= rf_rs1_data;
        pixt_wend_q   <= rf_rs2_data;
        pixt_inside_q <= pixt_in_window_live;
      end

      if ((state_q == CORE_MEMORY) && pixt_rmw && (mem_op_step == 2'd1) && mem_ack)
        pixt_inside_q <= pixt_in_window;
    end
  end

  logic [15:0]           pix_xy_conv;
  logic [4:0]            pix_xy_yshift;
  logic [4:0]            pix_xy_xsh;
  logic [DATA_WIDTH-1:0] pix_xy_linear;
  assign pix_xy_conv   = is_mv_store ? io_convdp : io_convsp;
  assign pix_xy_yshift = 5'd31 - pix_xy_conv[4:0];
  always_comb begin
    unique case (io_psize[4:0])
      5'd1:    pix_xy_xsh = 5'd0;
      5'd2:    pix_xy_xsh = 5'd1;
      5'd4:    pix_xy_xsh = 5'd2;
      5'd8:    pix_xy_xsh = 5'd3;
      5'd16:   pix_xy_xsh = 5'd4;
      default: pix_xy_xsh = 5'd0;
    endcase
  end
  assign pix_xy_linear = (({{16{mv_ptr[DATA_WIDTH-1]}}, mv_ptr[DATA_WIDTH-1:16]} << pix_xy_yshift)
                          + ({{16{mv_ptr[15]}}, mv_ptr[15:0]} << pix_xy_xsh))
                         + rf_rs3_data;

  assign mv_addr     = decoded.xy_addr ? pix_xy_linear
                     : mv_predec       ? (mv_ptr - mv_fs_ext) : mv_ptr;
  assign mv_ptr_new  = mv_predec ? (mv_ptr - mv_fs_ext) : (mv_ptr + mv_fs_ext);

  logic [4:0]            pix_xy_dst_yshift;
  logic [DATA_WIDTH-1:0] pix_xy_dst_linear;
  assign pix_xy_dst_yshift = 5'd31 - io_convdp[4:0];
  assign pix_xy_dst_linear =
      (({{16{rf_rs2_data[DATA_WIDTH-1]}}, rf_rs2_data[DATA_WIDTH-1:16]} << pix_xy_dst_yshift)
       + ({{16{rf_rs2_data[15]}}, rf_rs2_data[15:0]} << pix_xy_xsh))
      + rf_rs3_data;

  logic                  is_mv_m2m, is_move_off_m2m_pi;
  logic                  is_move_abs_m2m_pi, is_m2m_dst_only_pi;
  logic                  is_movb_off_m2m, is_movb_abs_m2m;
  logic                  is_move_off_m2m, is_move_abs_m2m;
  logic                  m2m_same_reg, m2m_src_wr;
  logic [DATA_WIDTH-1:0] m2m_src_addr, m2m_dst_addr, m2m_src_new, m2m_dst_new;
  logic [DATA_WIDTH-1:0] m2m_src_addr_q, m2m_dst_addr_q;
  logic [DATA_WIDTH-1:0] m2m_src_offset, m2m_dst_offset;
  assign is_movb_off_m2m = (decoded.iclass == INSTR_MOVB_OFF_M2M);
  assign is_movb_abs_m2m = (decoded.iclass == INSTR_MOVB_ABS_M2M);
  assign is_move_off_m2m = (decoded.iclass == INSTR_MOVE_OFF_M2M);
  assign is_move_abs_m2m = (decoded.iclass == INSTR_MOVE_ABS_M2M);
  assign is_move_off_m2m_pi = (decoded.iclass == INSTR_MOVE_OFF_M2M_PI);
  assign is_move_abs_m2m_pi = (decoded.iclass == INSTR_MOVE_ABS_M2M_PI);
  assign is_m2m_dst_only_pi = is_move_off_m2m_pi || is_move_abs_m2m_pi;
  assign is_mv_m2m       = (decoded.iclass == INSTR_MOVE_FIELD_M2M)
                        || is_m2m_dst_only_pi
                        || is_movb_off_m2m || is_movb_abs_m2m
                        || is_move_off_m2m || is_move_abs_m2m;
  assign m2m_same_reg = (decoded.rs_idx == decoded.rd_idx);
  assign m2m_src_offset =
      {{(DATA_WIDTH-INSTR_WORD_WIDTH){imm_lo_q[INSTR_WORD_WIDTH-1]}}, imm_lo_q};
  assign m2m_dst_offset =
      {{(DATA_WIDTH-INSTR_WORD_WIDTH){imm_hi_q[INSTR_WORD_WIDTH-1]}}, imm_hi_q};

  assign m2m_src_addr = (is_movb_abs_m2m || is_move_abs_m2m)
                      ? {imm_hi_q, imm_lo_q}
                      : is_move_abs_m2m_pi ? {imm_hi_q, imm_lo_q}
                      : (is_movb_off_m2m || is_move_off_m2m)
                      ? (rf_rs1_data + m2m_src_offset)
                      : is_move_off_m2m_pi ? (rf_rs1_data + m2m_src_offset)
                      : decoded.xy_addr ? pix_xy_linear
                      : mv_predec       ? (rf_rs1_data - mv_fs_ext) : rf_rs1_data;
  assign m2m_dst_addr = (is_movb_abs_m2m || is_move_abs_m2m)
                      ? {imm_ext_hi_q, imm_ext_lo_q}
                      : (is_movb_off_m2m || is_move_off_m2m)
                      ? (rf_rs2_data + m2m_dst_offset)
                      : decoded.xy_addr ? pix_xy_dst_linear
                      : mv_predec       ? (rf_rs2_data - mv_fs_ext) : rf_rs2_data;
  assign m2m_src_new  = mv_predec ? (rf_rs1_data - mv_fs_ext) : (rf_rs1_data + mv_fs_ext);
  assign m2m_dst_new  = mv_predec ? (rf_rs2_data - mv_fs_ext) : (rf_rs2_data + mv_fs_ext);

  always_ff @(posedge clk) begin
    if (rst) begin
      mv_addr_q        <= '0;
      mv_store_data_q  <= '0;
      m2m_src_addr_q   <= '0;
      m2m_dst_addr_q   <= '0;
    end else if (state_q == CORE_EXECUTE) begin
      mv_addr_q        <= mv_addr;
      mv_store_data_q  <= rf_rs1_data;
      m2m_src_addr_q   <= m2m_src_addr;
      m2m_dst_addr_q   <= (m2m_same_reg && mv_incdec
                           && !is_m2m_dst_only_pi)
                        ? (mv_predec ? (m2m_dst_addr - mv_fs_ext)
                                     : (m2m_dst_addr + mv_fs_ext))
                        : m2m_dst_addr;
    end
  end

  assign m2m_src_wr   = (state_q == CORE_MEMORY) && is_mv_m2m && mv_incdec
                     && !is_m2m_dst_only_pi
                     && (mem_op_step == 2'd0) && mem_ack;

  logic fill_wb, pblt_wb_saddr, pblt_wb_daddr;
  logic fill_w1_daddr_wb, fill_w1_dydx_wb;
  logic pblt_w1_daddr_wb, pblt_w1_dydx_wb;
  logic common_daddr_wb, common_dydx_wb, graphics_wb;
  assign fill_wb       = (state_q == CORE_FILL_WB) && !fill_w3_empty_q;
  assign pblt_wb_saddr = (state_q == CORE_PBLT_WB);
  assign pblt_wb_daddr = (state_q == CORE_PBLT_WB2) && !pblt_w3_empty_q;
  assign fill_w1_daddr_wb = (state_q == CORE_FILL_WIN_HIT) && fill_array_hit;
  assign fill_w1_dydx_wb  = (state_q == CORE_FILL_W1_DYDX);
  assign pblt_w1_daddr_wb = (state_q == CORE_PBLT_WIN_HIT) && pblt_array_hit;
  assign pblt_w1_dydx_wb  = (state_q == CORE_PBLT_W1_DYDX);
  assign common_daddr_wb = fill_w1_daddr_wb || pblt_w1_daddr_wb;
  assign common_dydx_wb  = fill_w1_dydx_wb  || pblt_w1_dydx_wb;

  logic array_ckpt_b0_wb, array_ckpt_b2_wb, array_ckpt_b10_wb;
  logic array_ckpt_b11_wb, array_ckpt_b12_wb, array_ckpt_b13_wb;
  logic array_ckpt_b14_wb, array_ckpt_wb, array_checkpoint;
  logic [DATA_WIDTH-1:0] array_ckpt_saddr, array_ckpt_daddr;
  logic [DATA_WIDTH-1:0] array_ckpt_cursor, array_ckpt_dims;
  logic [DATA_WIDTH-1:0] array_ckpt_b12_data, array_ckpt_b13_data;
  logic [DATA_WIDTH-1:0] array_ckpt_b14_data;
  assign array_checkpoint   = (state_q == CORE_ARRAY_CKPT_B14);
  assign array_ckpt_b0_wb   = (state_q == CORE_ARRAY_CKPT_B0) && is_pblt;
  assign array_ckpt_b2_wb   = (state_q == CORE_ARRAY_CKPT_B2);
  assign array_ckpt_b10_wb  = (state_q == CORE_ARRAY_CKPT_B10);
  assign array_ckpt_b11_wb  = (state_q == CORE_ARRAY_CKPT_B11);
  assign array_ckpt_b12_wb  = (state_q == CORE_ARRAY_CKPT_B12);
  assign array_ckpt_b13_wb  = (state_q == CORE_ARRAY_CKPT_B13) && is_pblt;
  assign array_ckpt_b14_wb  = array_checkpoint;
  assign array_ckpt_wb = array_ckpt_b0_wb || array_ckpt_b2_wb
                       || array_ckpt_b10_wb || array_ckpt_b11_wb
                       || array_ckpt_b12_wb || array_ckpt_b13_wb
                       || array_ckpt_b14_wb;
  assign array_ckpt_saddr = pblt_hrev_q
                          ? pblt_src_addr_q - pblt_src_step
                          : pblt_src_addr_q;
  assign array_ckpt_daddr = is_fill ? fill_addr_q
                          : pblt_hrev_q
                          ? pblt_dst_addr_q - pblt_psize_ext
                          : pblt_dst_addr_q;
  assign array_ckpt_cursor = is_fill ? {fill_y_q, fill_x_q}
                                     : {pblt_y_q, pblt_x_q};
  assign array_ckpt_dims = is_fill ? {fill_dy_q, fill_dx_q}
                                   : {pblt_dy_q, pblt_dx_q};
  assign array_ckpt_b12_data = is_fill ? fill_result_q : pblt_src_result_q;
  assign array_ckpt_b13_data = pblt_dst_result_q;
  assign array_ckpt_b14_data = is_fill ? fill_daddr_raw_q
                                       : pblt_dst_xy_raw_q;

  logic line_wb_d, line_wb_daddr, line_wb_count, line_wb;
  logic line_checkpoint;
  assign line_wb_d     = (state_q == CORE_LINE_WB_D)
                      || (state_q == CORE_LINE_CKPT_D);
  assign line_wb_daddr = (state_q == CORE_LINE_WB_DADDR)
                      || (state_q == CORE_LINE_CKPT_DADDR);
  assign line_wb_count = (state_q == CORE_LINE_WB_COUNT)
                      || (state_q == CORE_LINE_CKPT_COUNT);
  assign line_checkpoint = (state_q == CORE_LINE_CKPT_COUNT);
  assign line_wb       = line_wb_d || line_wb_daddr || line_wb_count;
  assign graphics_wb   = fill_wb || pblt_wb_saddr || pblt_wb_daddr
                       || common_daddr_wb || common_dydx_wb || array_ckpt_wb
                       || line_wb;

  logic int_sp_wb;
  assign int_sp_wb = (state_q == CORE_INT_DONE) && int_push_q;
  assign rf_wr_en   = ((state_q == CORE_WRITEBACK)
                       && decoded.wb_reg_en
                       && dsj_precondition

                       && !(is_mv_m2m && !is_m2m_dst_only_pi && m2m_same_reg)
                       && !div_suppress_wb)
                   || mmfm_pop_wr
                   || mv_load_ptr_wr
                   || m2m_src_wr
                   || graphics_wb
                   || int_sp_wb;
  assign rf_wr_file = int_sp_wb ? REG_FILE_A
                    : graphics_wb ? REG_FILE_B : decoded.rd_file;
  assign rf_wr_idx  = int_sp_wb ? REG_SP_IDX
                    : line_wb_count              ? B_COUNT_IDX
                    : array_ckpt_b14_wb           ? reg_idx_t'(14)
                    : array_ckpt_b13_wb           ? reg_idx_t'(13)
                    : array_ckpt_b12_wb           ? reg_idx_t'(12)
                    : array_ckpt_b11_wb           ? reg_idx_t'(11)
                    : array_ckpt_b10_wb           ? reg_idx_t'(10)
                    : common_dydx_wb              ? B_DYDX_IDX
                    : (fill_wb || pblt_wb_daddr || line_wb_daddr
                       || array_ckpt_b2_wb)        ? B_DADDR_IDX
                    : common_daddr_wb             ? B_DADDR_IDX
                    : (pblt_wb_saddr || line_wb_d || array_ckpt_b0_wb)
                                                  ? B_SADDR_IDX
                    : mmfm_pop_wr                ? mm_iter_idx
                    : (mv_load_ptr_wr || m2m_src_wr) ? decoded.rs_idx
                    : ((is_mpy || is_div) && pair_wb_step) ? (decoded.rd_idx + 4'd1)
                                                     : decoded.rd_idx;

  logic [4:0]            exgf_cur_fs;
  logic                  exgf_cur_fe;
  logic [DATA_WIDTH-1:0] exgf_new_rd;
  logic [DATA_WIDTH-1:0] exgf_new_st;
  assign exgf_cur_fs = instr_word_q[9] ? st_value[ST_FS1_HI:ST_FS1_LO]
                                       : st_value[ST_FS0_HI:ST_FS0_LO];
  assign exgf_cur_fe = instr_word_q[9] ? st_value[ST_FE1_BIT]
                                       : st_value[ST_FE0_BIT];
  assign exgf_new_rd = {{(DATA_WIDTH-6){1'b0}}, exgf_cur_fe, exgf_cur_fs};
  always_comb begin
    exgf_new_st = st_value;
    if (instr_word_q[9]) begin
      exgf_new_st[ST_FS1_HI:ST_FS1_LO] = rf_rs2_data[4:0];
      exgf_new_st[ST_FE1_BIT]          = rf_rs2_data[5];
    end else begin
      exgf_new_st[ST_FS0_HI:ST_FS0_LO] = rf_rs2_data[4:0];
      exgf_new_st[ST_FE0_BIT]          = rf_rs2_data[5];
    end
  end

  logic [15:0] xy_rs_x, xy_rs_y, xy_rd_x, xy_rd_y;
  logic [15:0] xy_x_add, xy_y_add, xy_x_sub, xy_y_sub;
  logic [DATA_WIDTH-1:0] addxy_result, subxy_result;
  alu_flags_t            addxy_flags, subxy_flags;
  assign xy_rs_x = rf_rs1_data[15:0];
  assign xy_rs_y = rf_rs1_data[DATA_WIDTH-1:16];
  assign xy_rd_x = rf_rs2_data[15:0];
  assign xy_rd_y = rf_rs2_data[DATA_WIDTH-1:16];
  assign xy_x_add = xy_rd_x + xy_rs_x;
  assign xy_y_add = xy_rd_y + xy_rs_y;
  assign xy_x_sub = xy_rd_x - xy_rs_x;
  assign xy_y_sub = xy_rd_y - xy_rs_y;
  assign addxy_result = {xy_y_add, xy_x_add};
  assign subxy_result = {xy_y_sub, xy_x_sub};
  assign addxy_flags = '{n: (xy_x_add == 16'd0), c: xy_y_add[15],
                          z: (xy_y_add == 16'd0), v: xy_x_add[15]};
  assign subxy_flags = '{
      n: (xy_x_sub == 16'd0),
      c: ($signed(xy_rs_y) > $signed(xy_rd_y)),
      z: (xy_y_sub == 16'd0),
      v: ($signed(xy_rs_x) > $signed(xy_rd_x))
  };

  alu_flags_t cmpxy_flags;
  assign cmpxy_flags = '{n: (xy_x_sub == 16'd0), c: xy_y_sub[15],
                          z: (xy_y_sub == 16'd0), v: xy_x_sub[15]};

  logic [15:0] cpw_pt_x, cpw_pt_y, cpw_ws_x, cpw_ws_y, cpw_we_x, cpw_we_y;
  logic        cpw_b5, cpw_b6, cpw_b7, cpw_b8;
  logic [DATA_WIDTH-1:0] cpw_result;
  alu_flags_t  cpw_flags;
  assign cpw_pt_x = rf_rs1_data[15:0];
  assign cpw_pt_y = rf_rs1_data[DATA_WIDTH-1:16];
  assign cpw_ws_x = rf_rs2_data[15:0];
  assign cpw_ws_y = rf_rs2_data[DATA_WIDTH-1:16];
  assign cpw_we_x = rf_rs3_data[15:0];
  assign cpw_we_y = rf_rs3_data[DATA_WIDTH-1:16];
  assign cpw_b5 = ($signed(cpw_ws_x) > $signed(cpw_pt_x));
  assign cpw_b6 = ($signed(cpw_pt_x) > $signed(cpw_we_x));
  assign cpw_b7 = ($signed(cpw_ws_y) > $signed(cpw_pt_y));
  assign cpw_b8 = ($signed(cpw_pt_y) > $signed(cpw_we_y));
  assign cpw_result = {{(DATA_WIDTH-9){1'b0}}, cpw_b8, cpw_b7, cpw_b6, cpw_b5, 5'b0};
  assign cpw_flags  = '{n: 1'b0, c: 1'b0, z: 1'b0,
                         v: (cpw_b5 | cpw_b6 | cpw_b7 | cpw_b8)};

  logic [4:0]            cvxyl_ydp_shift;
  logic [4:0]            cvxyl_xsh;
  logic [DATA_WIDTH-1:0] cvxyl_ypart, cvxyl_xpart, cvxyl_result;
  assign cvxyl_ydp_shift = 5'd31 - io_convdp[4:0];
  always_comb begin
    unique case (io_psize[4:0])
      5'd1:    cvxyl_xsh = 5'd0;
      5'd2:    cvxyl_xsh = 5'd1;
      5'd4:    cvxyl_xsh = 5'd2;
      5'd8:    cvxyl_xsh = 5'd3;
      5'd16:   cvxyl_xsh = 5'd4;
      default: cvxyl_xsh = 5'd0;
    endcase
  end

  assign cvxyl_ypart  = {{16{rf_rs1_data[DATA_WIDTH-1]}}, rf_rs1_data[DATA_WIDTH-1:16]}
                        << cvxyl_ydp_shift;
  assign cvxyl_xpart  = {{16{rf_rs1_data[15]}}, rf_rs1_data[15:0]} << cvxyl_xsh;
  assign cvxyl_result = (cvxyl_ypart + cvxyl_xpart) + rf_rs3_data;

  logic                  is_mpy, mpy_signed, mpy_rd_even;
  logic signed [63:0]    mpy_sprod;
  logic        [63:0]    mpy_uprod, mpy_product, mpy_product_q;
  assign is_mpy      = (decoded.iclass == INSTR_MPYS) || (decoded.iclass == INSTR_MPYU);
  assign mpy_signed  = (decoded.iclass == INSTR_MPYS);
  assign mpy_rd_even = (decoded.rd_idx[0] == 1'b0);

  logic [4:0]            mpy_fs1;
  logic [DATA_WIDTH-1:0] mpy_fmask;
  logic [DATA_WIDTH-1:0] mpy_rs_field;
  assign mpy_fs1   = st_value[ST_FS1_HI:ST_FS1_LO];
  assign mpy_fmask = (32'd1 << mpy_fs1) - 32'd1;
  always_comb begin
    if (mpy_fs1 == 5'd0) begin
      mpy_rs_field = rf_rs1_data;
    end else if (mpy_signed && rf_rs1_data[mpy_fs1 - 5'd1]) begin
      mpy_rs_field = (rf_rs1_data & mpy_fmask) | ~mpy_fmask;
    end else begin
      mpy_rs_field = rf_rs1_data & mpy_fmask;
    end
  end

  assign mpy_sprod   = $signed(rf_rs2_data) * $signed(mpy_rs_field);
  assign mpy_uprod   = rf_rs2_data * mpy_rs_field;
  assign mpy_product = mpy_signed ? unsigned'(mpy_sprod) : mpy_uprod;

  logic                  is_div, is_divu, is_modu, is_divs, is_mods;
  logic                  is_signed_div, is_div_mod, div_rd_even, div_use_pair;
  logic [2*DATA_WIDTH-1:0] div_dividend;
  logic [DATA_WIDTH-1:0]   div_divisor, div_quotient, div_remainder;
  logic                    div_start, div_busy, div_done, div_overflow;
  assign is_divu       = (decoded.iclass == INSTR_DIVU);
  assign is_modu       = (decoded.iclass == INSTR_MODU);
  assign is_divs       = (decoded.iclass == INSTR_DIVS);
  assign is_mods       = (decoded.iclass == INSTR_MODS);
  assign is_div        = is_divu || is_modu || is_divs || is_mods;
  assign is_signed_div = is_divs || is_mods;
  assign is_div_mod    = is_modu || is_mods;
  assign div_rd_even   = (decoded.rd_idx[0] == 1'b0);

  assign div_use_pair  = (is_divu || is_divs) && div_rd_even;

  logic div_dvd_sign, div_dvs_sign, div_result_neg;
  logic div_dvd_sign_q, div_dvs_sign_q;
  assign div_dvd_sign = is_signed_div && rf_rs2_data[DATA_WIDTH-1];
  assign div_dvs_sign = is_signed_div && rf_rs1_data[DATA_WIDTH-1];
  assign div_result_neg = div_dvd_sign_q ^ div_dvs_sign_q;

  always_ff @(posedge clk) begin
    if (rst) begin
      div_dvd_sign_q <= 1'b0;
      div_dvs_sign_q <= 1'b0;
    end else if (state_q == CORE_EXECUTE && is_div) begin
      div_dvd_sign_q <= div_dvd_sign;
      div_dvs_sign_q <= div_dvs_sign;
    end
  end

  logic [DATA_WIDTH-1:0]   rd_abs;
  logic [2*DATA_WIDTH-1:0] raw64, abs64;
  assign rd_abs = rf_rs2_data[DATA_WIDTH-1] ? (~rf_rs2_data + 1'b1) : rf_rs2_data;
  assign raw64  = {rf_rs2_data, rf_rs3_data};
  assign abs64  = rf_rs2_data[DATA_WIDTH-1] ? (~raw64 + 1'b1) : raw64;
  always_comb begin
    if (!is_signed_div)
      div_dividend = div_use_pair ? raw64 : {{DATA_WIDTH{1'b0}}, rf_rs2_data};
    else if (div_use_pair)
      div_dividend = abs64;
    else
      div_dividend = {{DATA_WIDTH{1'b0}}, rd_abs};
  end
  assign div_divisor = div_dvs_sign ? (~rf_rs1_data + 1'b1) : rf_rs1_data;

  assign div_start = (state_q == CORE_EXECUTE) && is_div;

  tms34010_divider u_divider (
    .clk       (clk),
    .rst       (rst),
    .start     (div_start),
    .dividend  (div_dividend),
    .divisor   (div_divisor),
    .busy      (div_busy),
    .done      (div_done),
    .quotient  (div_quotient),
    .remainder (div_remainder),
    .overflow  (div_overflow)
  );

  logic [DATA_WIDTH-1:0] div_quot_out, div_rem_out, div_result_main;
  assign div_quot_out = div_result_neg  ? (~div_quotient  + 1'b1) : div_quotient;
  assign div_rem_out  = div_dvd_sign_q  ? (~div_remainder + 1'b1) : div_remainder;
  assign div_result_main = is_div_mod ? div_rem_out : div_quot_out;

  logic div_signed_ovf, div_v;
  assign div_signed_ovf = div_overflow
    || (is_signed_div &&
        (div_result_neg ? (div_quotient[DATA_WIDTH-1] && (div_quotient[DATA_WIDTH-2:0] != '0))
                        :  div_quotient[DATA_WIDTH-1]));
  assign div_v = is_signed_div ? div_signed_ovf : div_overflow;

  assign div_suppress_wb = is_div && div_v
                         && !(is_mods && !div_overflow);

  logic is_pair_wb, pair_second_pass, pair_wb_step;
  assign is_pair_wb = (is_mpy && mpy_rd_even)
                   || (div_use_pair && !div_v);
  assign pair_second_pass = is_pair_wb && (pair_wb_step == 1'b0);

  always_ff @(posedge clk) begin
    if (rst) begin
      mpy_product_q <= '0;
      pair_wb_step  <= 1'b0;
    end else begin
      if (state_q == CORE_EXECUTE && is_mpy) begin
        mpy_product_q <= mpy_product;
      end

      if (state_q == CORE_WRITEBACK) begin
        pair_wb_step <= pair_second_pass ? 1'b1 : 1'b0;
      end else begin
        pair_wb_step <= 1'b0;
      end
    end
  end

  logic [4:0]            fs_selected;
  logic [DATA_WIDTH-1:0] field_mask;
  logic                  field_msb;
  logic [DATA_WIDTH-1:0] sext_result;
  logic [DATA_WIDTH-1:0] zext_result;
  assign fs_selected = instr_word_q[9]
                     ? st_value[ST_FS1_HI:ST_FS1_LO]
                     : st_value[ST_FS0_HI:ST_FS0_LO];
  always_comb begin
    if (fs_selected == 5'd0) begin

      field_mask  = '1;
      field_msb   = rf_rs2_data[DATA_WIDTH-1];
      sext_result = rf_rs2_data;
      zext_result = rf_rs2_data;
    end else begin
      field_mask  = (32'd1 << fs_selected) - 32'd1;
      field_msb   = rf_rs2_data[fs_selected - 5'd1];
      sext_result = field_msb ? ((rf_rs2_data & field_mask) | ~field_mask)
                              :  (rf_rs2_data & field_mask);
      zext_result = rf_rs2_data & field_mask;
    end
  end

  logic [4:0]            lmo_bit_pos;
  logic [DATA_WIDTH-1:0] lmo_result;
  always_comb begin

    lmo_bit_pos = 5'd0;
    for (int i = 0; i < DATA_WIDTH; i++) begin
      if (rf_rs1_data[i]) lmo_bit_pos = i[4:0];
    end
    if (rf_rs1_data == '0)
      lmo_result = '0;
    else
      lmo_result = {{(DATA_WIDTH-5){1'b0}}, ~lmo_bit_pos};
  end

  logic [DATA_WIDTH-1:0] execute_wb_data;
  logic [DATA_WIDTH-1:0] execute_wb_data_q;
  logic [DATA_WIDTH-1:0] m2m_dst_new_q;

  always_comb begin
    unique case (decoded.iclass)
      INSTR_MOVX:   execute_wb_data =
          {rf_rs2_data[DATA_WIDTH-1:16], rf_rs1_data[15:0]};
      INSTR_MOVY:   execute_wb_data =
          {rf_rs1_data[DATA_WIDTH-1:16], rf_rs2_data[15:0]};
      INSTR_ADDXY:  execute_wb_data = addxy_result;
      INSTR_SUBXY:  execute_wb_data = subxy_result;
      INSTR_CPW:    execute_wb_data = cpw_result;
      INSTR_GETST:  execute_wb_data = st_value;
      INSTR_MOVE_FIELD_STORE,
      INSTR_MOVE_FIELD_LOAD:
                    execute_wb_data = mv_ptr_new;
      INSTR_MOVE_FIELD_M2M,
      INSTR_MOVE_OFF_M2M_PI,
      INSTR_MOVE_ABS_M2M_PI:
                    execute_wb_data = m2m_src_new;
      INSTR_CVXYL:  execute_wb_data = cvxyl_result;
      INSTR_GETPC,
      INSTR_EXGPC:  execute_wb_data = pc_value;
      INSTR_REV:    execute_wb_data = REV_VALUE;
      INSTR_LMO_RR: execute_wb_data = lmo_result;
      INSTR_SEXT:   execute_wb_data = sext_result;
      INSTR_ZEXT:   execute_wb_data = zext_result;
      INSTR_EXGF:   execute_wb_data = exgf_new_rd;
      default:      execute_wb_data =
          decoded.use_shifter ? shifter_result : alu_result;
    endcase
  end

  always_ff @(posedge clk) begin
    if (rst) begin
      execute_wb_data_q <= '0;
      m2m_dst_new_q     <= '0;
    end else if (state_q == CORE_EXECUTE) begin
      execute_wb_data_q <= execute_wb_data;
      m2m_dst_new_q     <= m2m_dst_new;
    end
  end

  always_comb begin
    if (int_sp_wb) begin

      rf_wr_data = rf_sp - WORD_BIT_SIZE_2;
    end else if (array_ckpt_b0_wb) begin
      rf_wr_data = array_ckpt_saddr;
    end else if (array_ckpt_b2_wb) begin
      rf_wr_data = array_ckpt_daddr;
    end else if (array_ckpt_b10_wb) begin
      rf_wr_data = array_ckpt_cursor;
    end else if (array_ckpt_b11_wb) begin
      rf_wr_data = array_ckpt_dims;
    end else if (array_ckpt_b12_wb) begin
      rf_wr_data = array_ckpt_b12_data;
    end else if (array_ckpt_b13_wb) begin
      rf_wr_data = array_ckpt_b13_data;
    end else if (array_ckpt_b14_wb) begin
      rf_wr_data = array_ckpt_b14_data;
    end else if (fill_w1_daddr_wb) begin
      rf_wr_data = fill_common_daddr;
    end else if (fill_w1_dydx_wb) begin
      rf_wr_data = fill_common_dydx;
    end else if (pblt_w1_daddr_wb) begin
      rf_wr_data = pblt_common_daddr;
    end else if (pblt_w1_dydx_wb) begin
      rf_wr_data = pblt_common_dydx;
    end else
    unique case (decoded.iclass)
      INSTR_DRAV:   rf_wr_data = drav_advance;

      INSTR_MPYS,
      INSTR_MPYU:   rf_wr_data = mpy_rd_even
                               ? (pair_wb_step ? mpy_product_q[31:0] : mpy_product_q[63:32])
                               : mpy_product_q[31:0];

      INSTR_DIVU,
      INSTR_DIVS:   rf_wr_data = (div_rd_even && pair_wb_step) ? div_rem_out
                                                              : div_quot_out;

      INSTR_MODU,
      INSTR_MODS:   rf_wr_data = div_rem_out;
      INSTR_MMTM:   rf_wr_data = mm_rp_q;

      INSTR_MMFM:   rf_wr_data = mmfm_pop_wr ? mem_rdata_eff : mm_rp_q;

      INSTR_MOVE_FIELD_STORE: rf_wr_data = execute_wb_data_q;

      INSTR_MOVE_FIELD_LOAD:
          rf_wr_data = mv_load_ptr_wr ? execute_wb_data_q : mv_load_data;

      INSTR_MOVE_FIELD_M2M,
      INSTR_MOVE_OFF_M2M_PI,
      INSTR_MOVE_ABS_M2M_PI:
          rf_wr_data = m2m_src_wr ? execute_wb_data_q : m2m_dst_new_q;

      INSTR_MOVE_ABS_LOAD,
      INSTR_MOVE_OFF_LOAD:  rf_wr_data = mv_load_data;
      INSTR_FILL_L,
      INSTR_FILL_XY: rf_wr_data = fill_win_en_q ? fill_result_q
                                               : fill_addr_q;
      INSTR_PIXBLT_LL: rf_wr_data = pblt_wb_saddr ? pblt_src_result_q
                                                  : pblt_dst_result_q;
      INSTR_LINE:    rf_wr_data = line_wb_d     ? line_d_q
                               : line_wb_daddr  ? line_daddr_q
                                                : line_count_q;
      default:      rf_wr_data = execute_wb_data_q;
    endcase
  end

  assign alu_op  = decoded.alu_op;
  always_comb begin
    unique case (decoded.iclass)
      INSTR_SUB_RR,
      INSTR_SUBB_RR,
      INSTR_ANDN_RR,
      INSTR_CMP_RR,
      INSTR_ADDK,
      INSTR_SUBK,
      INSTR_NEG,
      INSTR_NOT,
      INSTR_ABS,
      INSTR_ADDI_IW,
      INSTR_SUBI_IW,
      INSTR_CMPI_IW,
      INSTR_ADDI_IL,
      INSTR_SUBI_IL,
      INSTR_CMPI_IL,
      INSTR_ANDI_IL,
      INSTR_ORI_IL,
      INSTR_XORI_IL,
      INSTR_DSJ,
      INSTR_DSJEQ,
      INSTR_DSJNE,
      INSTR_DSJS,
      INSTR_BTST_K,
      INSTR_BTST_RR: alu_a = rf_rs2_data;
      INSTR_NEGB:    alu_a = '0;
      INSTR_PUSHST,
      INSTR_POPST,
      INSTR_CALL_RS,
      INSTR_CALLA,
      INSTR_CALLR,
      INSTR_RETS,
      INSTR_RETI,
      INSTR_TRAP:    alu_a = rf_rs2_data;
      default:       alu_a = rf_rs1_data;
    endcase
  end
  always_comb begin
    unique case (decoded.iclass)
      INSTR_MOVI_IW,
      INSTR_MOVI_IL,
      INSTR_ADDI_IW,
      INSTR_ADDI_IL,
      INSTR_ANDI_IL,
      INSTR_ORI_IL,
      INSTR_XORI_IL: alu_b = imm32;

      INSTR_SUBI_IW,
      INSTR_SUBI_IL,
      INSTR_CMPI_IW,
      INSTR_CMPI_IL: alu_b = ~imm32;
      INSTR_MOVK,
      INSTR_ADDK,
      INSTR_SUBK:   alu_b = (decoded.k5 == 5'd0)
                          ? K_ZERO_VALUE
                          : {{(DATA_WIDTH-5){1'b0}}, decoded.k5};
      INSTR_DSJ,
      INSTR_DSJEQ,
      INSTR_DSJNE,
      INSTR_DSJS:    alu_b = {{(DATA_WIDTH-5){1'b0}}, decoded.k5};
      INSTR_BTST_K:  alu_b = 32'd1 << decoded.k5;
      INSTR_BTST_RR: alu_b = 32'd1 << rf_rs1_data[4:0];
      INSTR_PUSHST,
      INSTR_POPST,
      INSTR_CALL_RS,
      INSTR_CALLA,
      INSTR_CALLR:   alu_b = WORD_BIT_SIZE;
      INSTR_RETS:    alu_b = WORD_BIT_SIZE + ({{(DATA_WIDTH-5){1'b0}}, decoded.k5} << 4);
      INSTR_RETI:    alu_b = WORD_BIT_SIZE_2;
      INSTR_TRAP:    alu_b = trap_skip_push ? 32'd0 : WORD_BIT_SIZE_2;

      INSTR_SUB_RR,
      INSTR_SUBB_RR,
      INSTR_ANDN_RR,
      INSTR_CMP_RR:  alu_b = rf_rs1_data;
      default:       alu_b = rf_rs2_data;
    endcase
  end
  assign alu_cin = st_c;

  assign st_flag_update_en = ((state_q == CORE_WRITEBACK) && decoded.wb_flags_en)
                           || fill_win_flag_wb;

  logic [DATA_WIDTH-1:0] setf_new_st;
  logic                  array_pbx_complete;
  assign array_pbx_complete = st_value[ST_PBX_BIT]
                           && (((state_q == CORE_FILL_WB) && is_fill)
                               || ((state_q == CORE_PBLT_WB2) && is_pblt));
  always_comb begin
    setf_new_st = st_value;
    if (instr_word_q[9]) begin

      setf_new_st[ST_FS1_HI:ST_FS1_LO] = instr_word_q[4:0];
      setf_new_st[ST_FE1_BIT]          = instr_word_q[5];
    end else begin

      setf_new_st[ST_FS0_HI:ST_FS0_LO] = instr_word_q[4:0];
      setf_new_st[ST_FE0_BIT]          = instr_word_q[5];
    end
  end

  assign st_write_en = ((state_q == CORE_WRITEBACK)
                    && ((decoded.iclass == INSTR_PUTST) ||
                        (decoded.iclass == INSTR_SETF)  ||
                        (decoded.iclass == INSTR_EXGF)  ||
                        (decoded.iclass == INSTR_DINT)  ||
                        (decoded.iclass == INSTR_EINT)  ||
                        (decoded.iclass == INSTR_POPST) ||
                        (decoded.iclass == INSTR_RETI)  ||
                        (decoded.iclass == INSTR_TRAP)))
                    || (state_q == CORE_INT_DONE)
                    || array_pbx_complete;
  always_comb begin
    if (state_q == CORE_INT_DONE) begin

      st_write_data = ST_RESET_VALUE;
    end else if (array_pbx_complete) begin

      st_write_data = st_value;
      st_write_data[ST_PBX_BIT] = 1'b0;
      if ((is_fill && fill_win_en_q) || (is_pblt && pblt_win_en_q))
        st_write_data[ST_V_BIT] = fill_win_violation;
    end else
    unique case (decoded.iclass)
      INSTR_PUTST: st_write_data = rf_rs1_data;
      INSTR_SETF:  st_write_data = setf_new_st;
      INSTR_EXGF:  st_write_data = exgf_new_st;
      INSTR_DINT:  st_write_data = st_value & ~(32'd1 << ST_IE_BIT);
      INSTR_EINT:  st_write_data = st_value |  (32'd1 << ST_IE_BIT);
      INSTR_POPST: st_write_data = mem_rdata_eff;
      INSTR_RETI:  st_write_data = popped_st_q;
      INSTR_TRAP:  st_write_data = ST_RESET_VALUE;
      default:     st_write_data = '0;
    endcase
  end

  logic branch_taken;
  always_comb begin
    unique case (decoded.branch_cc)
      CC_UC:   branch_taken = 1'b1;
      CC_LO:   branch_taken = st_c;
      CC_LS:   branch_taken = st_c | st_z;
      CC_HI:   branch_taken = !st_c & !st_z;
      CC_LT:   branch_taken = st_n ^ st_v;
      CC_LE:   branch_taken = (st_n ^ st_v) | st_z;
      CC_GT:   branch_taken = !(st_n ^ st_v) & !st_z;
      CC_GE:   branch_taken = !(st_n ^ st_v);
      CC_EQ:   branch_taken = st_z;
      CC_NE:   branch_taken = !st_z;
      CC_HS:   branch_taken = !st_c;
      CC_C:    branch_taken = st_c;
      CC_V:    branch_taken = st_v;
      CC_NV:   branch_taken = !st_v;
      CC_N:    branch_taken = st_n;
      CC_NN:   branch_taken = !st_n;
      default: branch_taken = 1'b0;
    endcase
  end

  always_comb begin
    pc_load_en    = 1'b0;
    pc_load_value = '0;
    if (state_q == CORE_WRITEBACK) begin
      unique case (decoded.iclass)
        INSTR_JRCC_SHORT: begin
          if (branch_taken) begin
            pc_load_en    = 1'b1;
            pc_load_value = branch_target_short;
          end
        end
        INSTR_JRCC_LONG: begin
          if (branch_taken) begin
            pc_load_en    = 1'b1;
            pc_load_value = branch_target_long;
          end
        end
        INSTR_JUMP_RS: begin

          pc_load_en    = 1'b1;
          pc_load_value = {rf_rs1_data[ADDR_WIDTH-1:4], 4'h0};
        end
        INSTR_EXGPC: begin

          pc_load_en    = 1'b1;
          pc_load_value = {rf_rs2_data[ADDR_WIDTH-1:4], 4'h0};
        end
        INSTR_DSJ,
        INSTR_DSJEQ,
        INSTR_DSJNE: begin

          if (dsj_precondition && dsj_rd_nonzero) begin
            pc_load_en    = 1'b1;
            pc_load_value = branch_target_long;
          end
        end
        INSTR_JACC: begin

          if (branch_taken) begin
            pc_load_en    = 1'b1;
            pc_load_value = branch_target_jacc;
          end
        end
        INSTR_DSJS: begin

          if (dsj_rd_nonzero) begin
            pc_load_en    = 1'b1;
            pc_load_value = branch_target_dsjs;
          end
        end
        INSTR_CALL_RS: begin

          pc_load_en    = 1'b1;
          pc_load_value = {rf_rs1_data[ADDR_WIDTH-1:4], 4'h0};
        end
        INSTR_CALLA: begin

          pc_load_en    = 1'b1;
          pc_load_value = branch_target_jacc;
        end
        INSTR_CALLR: begin

          pc_load_en    = 1'b1;
          pc_load_value = branch_target_long;
        end
        INSTR_RETS: begin

          pc_load_en    = 1'b1;
          pc_load_value = mem_rdata_eff;
        end
        INSTR_RETI: begin

          pc_load_en    = 1'b1;
          pc_load_value = popped_pc_q;
        end
        INSTR_TRAP: begin

          pc_load_en    = 1'b1;
          pc_load_value = popped_pc_q;
        end
        default: ;
      endcase
    end else if (state_q == CORE_RESET && !rst && mem_ack) begin

      pc_load_en    = 1'b1;
      pc_load_value = mem_rdata_eff;
    end else if (state_q == CORE_INT_DONE) begin

      pc_load_en    = 1'b1;
      pc_load_value = popped_pc_q;
    end
  end

  tms34010_regfile u_regfile (
    .clk      (clk),
    .rst      (rst),
    .rs1_file (rf_rs1_file),
    .rs1_idx  (rf_rs1_idx),
    .rs1_data (rf_rs1_data),
    .rs2_file (rf_rs2_file),
    .rs2_idx  (rf_rs2_idx),
    .rs2_data (rf_rs2_data),
    .rs3_file (rf_rs3_file),
    .rs3_idx  (rf_rs3_idx),
    .rs3_data (rf_rs3_data),
    .wr_en    (rf_wr_en),
    .wr_file  (rf_wr_file),
    .wr_idx   (rf_wr_idx),
    .wr_data  (rf_wr_data),
    .sp_o     (rf_sp)
  );

  logic                  io_is_io;
  logic [15:0]           io_rdata16;
  logic [15:0]           io_rdata_next16;
  logic [15:0]           io_psize;
  logic [15:0]           io_convdp;
  logic [15:0]           io_convsp;
  logic [15:0]           io_control;
  logic [15:0]           io_pmask;
  logic                  io_pixel_srt;
  logic [15:0]           io_intenb;
  logic [15:0]           io_intpend;
  logic [15:0]           io_hstctlh;
  logic                  io_hlt;
  logic                  nmi_clear;
  logic                  wvp_set;
  logic [DATA_WIDTH-1:0] mem_rdata_eff;
  logic                  mem_we_int;
  tms34010_io_regs u_io_regs (
    .clk      (clk),
    .vclk_i   (vclk_i),
    .rst      (rst),
    .vclk_rst_i(vclk_rst_i),
    .video_hsync_n_i(video_hsync_n_i),
    .video_vsync_n_i(video_vsync_n_i),
    .hcs_n_i  (hcs_n_i),
    .host_req_i(host_req_i),
    .host_we_i(host_we_i),
    .host_reg_i(host_reg_i),
    .host_be_i(host_be_i),
    .host_wdata_i(host_wdata_i),
    .host_rdata_o(host_rdata_o),
    .host_ack_o(host_ack_o),
    .host_busy_o(host_busy_o),
    .hint_n_o (hint_n_o),
    .hlt_o    (io_hlt),
    .host_mem_req_o(host_mem_req_o),
    .host_mem_we_o(host_mem_we_o),
    .host_mem_addr_o(host_mem_addr_o),
    .host_mem_wdata_o(host_mem_wdata_o),
    .host_mem_is_io_o(host_mem_is_io_o),
    .host_mem_io_rdata_o(host_mem_io_rdata_o),
    .host_mem_rdata_i(host_mem_rdata_i),
    .host_mem_ack_i(host_mem_ack_i),
    .req      (mem_req && mem_ack),
    .we       (mem_we_int),
    .addr     (mem_addr),
    .req_addr_i(io_access_addr_q),
    .wdata    (io_write_data_q),
    .req_next_i(io_write_next_q),
    .req_next_addr_i(io_next_addr_q),
    .wdata_next_i(io_write_data_next_q),
    .rdata    (io_rdata16),
    .rdata_next(io_rdata_next16),
    .is_io    (io_is_io),
    .psize_o  (io_psize),
    .convdp_o (io_convdp),
    .convsp_o (io_convsp),
    .control_o(io_control),
    .pmask_o  (io_pmask),
    .pixel_srt_o(io_pixel_srt),
    .intenb_o (io_intenb),
    .intpend_o(io_intpend),
    .hstctlh_o(io_hstctlh),
    .refcnt_o (),
    .refresh_req_o(refresh_req_o),
    .refresh_row_o(refresh_row_o),
    .refresh_cbr_o(refresh_cbr_o),
    .hcount_o (),
    .vcount_o (dbg_vcount_o),
    .video_hsync_o(video_hsync_o),
    .video_vsync_o(video_vsync_o),
    .video_hblank_o(video_hblank_o),
    .video_vblank_o(video_vblank_o),
    .video_blank_o(video_blank_o),
    .video_hsync_oe_o(video_hsync_oe_o),
    .video_vsync_oe_o(video_vsync_oe_o),
    .dpyadr_o (),
    .screen_refresh_req_o(screen_refresh_req_o),
    .screen_refresh_ack_i(screen_refresh_ack_i),
    .screen_refresh_srfaddr_o(screen_refresh_srfaddr_o),
    .screen_refresh_dpytap_o(screen_refresh_dpytap_o),
    .screen_refresh_org_o(screen_refresh_org_o),
    .nmi_clear(nmi_clear),
    .wvp_set  (wvp_set),
    .dpyint_set(dpyint_set_i),
    .lint1_n_i(lint1_n_i),
    .lint2_n_i(lint2_n_i),
    .dbg_dpyint_pulse_o(dbg_dpyint_pulse_o),
    .dbg_iowr_o(dbg_iowr_o),
    .dbg_iowr_idx_o(dbg_iowr_idx_o),
    .dbg_iowr_data_o(dbg_iowr_data_o),
    .dbg_iowr2_o(dbg_iowr2_o),
    .dbg_iowr2_idx_o(dbg_iowr2_idx_o),
    .dbg_iowr2_data_o(dbg_iowr2_data_o),
    .dbg_iowr_host_o(dbg_iowr_host_o)
  );

  logic                  int_req;
  logic [ADDR_WIDTH-1:0] int_vector;
  tms34010_int_ctrl u_int_ctrl (
    .intpend   (io_intpend),
    .intenb    (io_intenb),
    .ie        (st_value[ST_IE_BIT]),
    .int_req   (int_req),
    .int_vector(int_vector)
  );

  logic nmi_req, nmi_nmim;
  assign nmi_req  = io_hstctlh[HSTCTL_NMI_BIT];
  assign nmi_nmim = io_hstctlh[HSTCTL_NMIM_BIT];

  logic int_take;
  assign int_take = nmi_req || int_req;

  logic [ADDR_WIDTH-1:0] int_vec_q;
  logic                  int_is_nmi_q;
  logic                  int_push_q;
  logic                  int_rewind_q;
  logic                  int_pbx_q;
  logic [ADDR_WIDTH-1:0] int_stack_pc;
  logic [DATA_WIDTH-1:0] int_stack_st;
  assign int_stack_pc = int_rewind_q
                      ? pc_value - ADDR_WIDTH'(INSTR_WORD_BITS) : pc_value;
  always_comb begin
    int_stack_st = st_value;
    if (int_pbx_q) int_stack_st[ST_PBX_BIT] = 1'b1;
  end
  always_ff @(posedge clk) begin
    if (rst) begin
      int_vec_q    <= '0;
      int_is_nmi_q <= 1'b0;
      int_push_q   <= 1'b0;
      int_rewind_q <= 1'b0;
      int_pbx_q    <= 1'b0;
    end else if (array_checkpoint && int_take) begin

      int_vec_q    <= nmi_req ? INT_VEC_NMI : int_vector;
      int_is_nmi_q <= nmi_req;
      int_push_q   <= nmi_req ? !nmi_nmim : 1'b1;
      int_rewind_q <= 1'b1;
      int_pbx_q    <= 1'b1;
    end else if (line_checkpoint && int_take) begin

      int_vec_q    <= nmi_req ? INT_VEC_NMI : int_vector;
      int_is_nmi_q <= nmi_req;
      int_push_q   <= nmi_req ? !nmi_nmim : 1'b1;
      int_rewind_q <= 1'b1;
      int_pbx_q    <= 1'b0;
    end else if (state_q == CORE_FETCH && int_take) begin
      int_vec_q    <= nmi_req ? INT_VEC_NMI : int_vector;
      int_is_nmi_q <= nmi_req;
      int_push_q   <= nmi_req ? !nmi_nmim : 1'b1;
      int_rewind_q <= 1'b0;
      int_pbx_q    <= 1'b0;
    end else if (state_q == CORE_DISPATCH && decoded.illegal_trap) begin

      int_vec_q    <= INT_VEC_ILLOP;
      int_is_nmi_q <= 1'b0;
      int_push_q   <= 1'b1;
      int_rewind_q <= 1'b0;
      int_pbx_q    <= 1'b0;
    end
  end
  assign nmi_clear = (state_q == CORE_INT_DONE) && int_is_nmi_q;

  assign mem_we = mem_we_int && !io_is_io;

  assign mem_srt = mem_req && io_pixel_srt && !io_is_io
                && ((state_q == CORE_DRAV)
                    || (state_q == CORE_LINE_DRAW)
                    || (state_q == CORE_FILL)
                    || (state_q == CORE_PBLT)
                    || ((state_q == CORE_MEMORY) && decoded.force_pixel));
  assign mem_is_io    = io_is_io;
  assign mem_io_we    = mem_we_int;
  assign mem_io_rdata = io_rdata16;

  logic [DATA_WIDTH-1:0] io_rdata_q;
  logic        io_is_io_q;
  logic [ADDR_WIDTH-1:0] io_access_addr_q;
  logic [15:0] io_write_data_q;
  logic        io_write_next_q;
  logic [ADDR_WIDTH-1:0] io_next_addr_q;
  logic [15:0] io_write_data_next_q;
  logic [FIELD_SIZE_WIDTH-1:0] io_request_size_q;
  logic [DATA_WIDTH-1:0] io_request_wdata_q;
  logic [DATA_WIDTH-1:0] io_rdata_words_q;
  logic [5:0]  io_field_width;
  logic [DATA_WIDTH-1:0] io_field_mask;
  logic [DATA_WIDTH-1:0] io_field_rdata;
  logic [DATA_WIDTH-1:0] io_field_wdata;
  logic [DATA_WIDTH-1:0] io_rdata_words;
  always_comb begin

    io_rdata_words = io_rdata_words_q;
    if (io_request_size_q
        >= FIELD_SIZE_WIDTH'(6'd32 - {2'b0, io_access_addr_q[3:0]}))
      io_field_width = 6'd32 - {2'b0, io_access_addr_q[3:0]};
    else
      io_field_width = io_request_size_q;
    io_field_mask = (io_field_width >= 6'd32)
                  ? 32'hFFFF_FFFF
                  : (32'h0000_0001 << io_field_width) - 32'h0000_0001;
    io_field_rdata =
        (io_rdata_words >> io_access_addr_q[3:0]) & io_field_mask;
    io_field_wdata =
        (io_rdata_words & ~(io_field_mask << io_access_addr_q[3:0]))
      | ((io_request_wdata_q & io_field_mask)
          << io_access_addr_q[3:0]);
  end
  always_ff @(posedge clk) begin
    if (rst) begin
      io_rdata_q       <= '0;
      io_is_io_q       <= 1'b0;
      io_access_addr_q <= '0;
      io_write_data_q  <= '0;
      io_write_next_q  <= 1'b0;
      io_next_addr_q   <= '0;
      io_write_data_next_q <= '0;
      io_request_size_q <= '0;
      io_request_wdata_q <= '0;
      io_rdata_words_q <= '0;
    end else begin

      if (mem_req) begin
        io_is_io_q       <= io_is_io;
        io_access_addr_q <= mem_addr;
        io_request_size_q <= mem_size;
        io_request_wdata_q <= mem_wdata;
        io_rdata_words_q <= {io_rdata_next16, io_rdata16};
        io_next_addr_q   <= {mem_addr[ADDR_WIDTH-1:4], 4'b0000}
                          + ADDR_WIDTH'(16);
      end

      if (io_is_io_q) begin
        io_rdata_q       <= io_field_rdata;
        io_write_data_q  <= io_field_wdata[15:0];
        io_write_next_q  <=
            ({2'b0, io_access_addr_q[3:0]} + io_request_size_q)
            > FIELD_SIZE_WIDTH'(16);
        io_write_data_next_q <= io_field_wdata[31:16];
      end
    end
  end
  assign mem_rdata_eff =
      io_is_io_q ? io_rdata_q : mem_rdata;

  tms34010_alu u_alu (
    .op    (alu_op),
    .a     (alu_a),
    .b     (alu_b),
    .cin   (alu_cin),
    .result(alu_result),
    .flags (alu_flags)
  );

  logic [SHIFT_AMOUNT_WIDTH-1:0] shifter_amount;
  always_comb begin
    unique case (decoded.iclass)
      INSTR_SLA_RR,
      INSTR_SLL_RR,
      INSTR_RL_RR:  shifter_amount = rf_rs1_data[SHIFT_AMOUNT_WIDTH-1:0];
      INSTR_SRA_RR,
      INSTR_SRL_RR: shifter_amount = (~rf_rs1_data[SHIFT_AMOUNT_WIDTH-1:0])
                                     + {{(SHIFT_AMOUNT_WIDTH-1){1'b0}}, 1'b1};
      default:      shifter_amount = decoded.k5;
    endcase
  end

  tms34010_shifter u_shifter (
    .op    (decoded.shift_op),
    .a     (rf_rs2_data),
    .amount(shifter_amount),
    .result(shifter_result),
    .flags (shifter_flags)
  );

  alu_flags_t  flag_input;
  always_comb begin
    if (fill_win_flag_wb) begin

      flag_input = '{n: 1'b0, c: 1'b0, z: 1'b0, v: fill_win_violation};
    end else
    unique case (decoded.iclass)
      INSTR_SETC:   flag_input = '{n: 1'b0, c: 1'b1, z: 1'b0, v: 1'b0};
      INSTR_CLRC:   flag_input = '{n: 1'b0, c: 1'b0, z: 1'b0, v: 1'b0};
      INSTR_LMO_RR: flag_input = '{n: 1'b0, c: 1'b0,
                                    z: (rf_rs1_data == '0), v: 1'b0};
      INSTR_SEXT:   flag_input = '{n: sext_result[DATA_WIDTH-1], c: 1'b0,
                                    z: (sext_result == '0), v: 1'b0};
      INSTR_ZEXT:   flag_input = '{n: 1'b0, c: 1'b0,
                                    z: (zext_result == '0), v: 1'b0};

      INSTR_MMTM:   flag_input = '{n: ~rf_rs2_data[DATA_WIDTH-1],
                                    c: 1'b0, z: 1'b0, v: 1'b0};

      INSTR_MOVE_FIELD_LOAD,
      INSTR_MOVE_ABS_LOAD,
      INSTR_MOVE_OFF_LOAD:  flag_input = '{n: mv_load_data[DATA_WIDTH-1],
                                    c: 1'b0, z: (mv_load_data == '0),
                                    v: (decoded.force_pixel && (mv_load_data != '0))};
      INSTR_ADDXY:  flag_input = addxy_flags;
      INSTR_SUBXY:  flag_input = subxy_flags;
      INSTR_CMPXY:  flag_input = cmpxy_flags;
      INSTR_CPW:    flag_input = cpw_flags;

      INSTR_MPYS,
      INSTR_MPYU:   flag_input = '{
          n: mpy_rd_even ? mpy_product_q[63] : mpy_product_q[DATA_WIDTH-1],
          c: 1'b0,
          z: mpy_rd_even ? (mpy_product_q == 64'd0)
                         : (mpy_product_q[DATA_WIDTH-1:0] == '0),
          v: 1'b0
      };

      INSTR_DIVU,
      INSTR_DIVS,
      INSTR_MODU,
      INSTR_MODS:   flag_input = '{
          n: is_divs && !div_overflow
             && ((div_quot_out == 32'h8000_0000)
                 || (div_result_neg && (div_quotient != '0))),
          c: 1'b0,
          z: (div_result_main == '0)
             && (is_div_mod ? !div_overflow : !div_v),
          v: div_v
      };
      default:      flag_input = decoded.use_shifter ? shifter_flags : alu_flags;
    endcase
  end

  alu_flags_t effective_flag_mask;
  always_comb begin
    effective_flag_mask = decoded.wb_flag_mask;
    if (is_div_mod && div_overflow) effective_flag_mask.z = 1'b0;
    if (fill_win_flag_wb)
      effective_flag_mask = '{n: 1'b0, c: 1'b0, z: 1'b0, v: 1'b1};
  end

  tms34010_status_reg u_status_reg (
    .clk             (clk),
    .rst             (rst),
    .flag_update_en  (st_flag_update_en),
    .flags_in        (flag_input),
    .flag_update_mask(effective_flag_mask),
    .st_write_en     (st_write_en),
    .st_write_data   (st_write_data),
    .st_o            (st_value),
    .n_o             (st_n),
    .c_o             (st_c),
    .z_o             (st_z),
    .v_o             (st_v)
  );

  always_comb begin

    state_d       = state_q;
    mem_req       = 1'b0;
    mem_we_int        = 1'b0;
    mem_addr      = '0;
    mem_size      = '0;
    mem_wdata     = '0;
    mem_iaq       = 1'b0;
    pc_advance_en = 1'b0;

    unique case (state_q)
      CORE_RESET: begin

        if (!rst) begin
          if (io_hlt) begin
            state_d = CORE_RESET_HALT;
          end else begin
            mem_req    = 1'b1;
            mem_we_int = 1'b0;
            mem_addr   = RESET_VECTOR_ADDR;
            mem_size   = MEM_SIZE_32;
            if (mem_ack) state_d = CORE_FETCH;
          end
        end
      end

      CORE_FETCH: begin

        if (int_take && !fetch_busy_q) begin
          state_d = (nmi_req && nmi_nmim) ? CORE_INT_VECTOR : CORE_INT_PUSH_PC;
        end else if (io_hlt && !fetch_busy_q) begin
          state_d = CORE_HOST_HALT;
        end else begin
          mem_req  = 1'b1;
          mem_we_int   = 1'b0;
          mem_addr = pc_value;
          mem_size = INSTR_WORD_BITS;
          mem_iaq  = 1'b1;
          if (mem_ack) begin
            if (int_take) begin

              state_d = (nmi_req && nmi_nmim) ? CORE_INT_VECTOR : CORE_INT_PUSH_PC;
            end else if (io_hlt) begin
              state_d = CORE_HOST_HALT;
            end else begin
              state_d       = CORE_DECODE;
              pc_advance_en = 1'b1;
            end
          end
        end
      end

      CORE_INT_PUSH_PC: begin

        mem_req   = 1'b1;
        mem_we_int = 1'b1;
        mem_addr  = rf_sp - WORD_BIT_SIZE;
        mem_size  = MEM_SIZE_32;
        mem_wdata = int_stack_pc;
        if (mem_ack) state_d = CORE_INT_PUSH_ST;
      end

      CORE_INT_PUSH_ST: begin

        mem_req   = 1'b1;
        mem_we_int = 1'b1;
        mem_addr  = rf_sp - WORD_BIT_SIZE_2;
        mem_size  = MEM_SIZE_32;
        mem_wdata = int_stack_st;
        if (mem_ack) state_d = CORE_INT_VECTOR;
      end

      CORE_INT_VECTOR: begin

        mem_req   = 1'b1;
        mem_we_int = 1'b0;
        mem_addr  = int_vec_q;
        mem_size  = MEM_SIZE_32;
        if (mem_ack) state_d = CORE_INT_DONE;
      end

      CORE_INT_DONE: begin

        state_d = CORE_FETCH;
      end

      CORE_DECODE: begin

        state_d = CORE_DECODE_WAIT;
      end

      CORE_DECODE_WAIT: begin

        state_d = CORE_DISPATCH;
      end

      CORE_DISPATCH: begin

        if (decoded.illegal_trap) begin
          state_d = CORE_INT_PUSH_PC;
        end else if (decoded.needs_imm64) begin
          state_d = CORE_FETCH_IMM_LO;
        end else if (decoded.needs_imm32) begin
          state_d = CORE_FETCH_IMM_LO;
        end else if (decoded.needs_imm16) begin
          state_d = CORE_FETCH_IMM_LO;
        end else begin
          state_d = CORE_EXECUTE;
        end
      end

      CORE_FETCH_IMM_LO: begin

        mem_req  = 1'b1;
        mem_we_int   = 1'b0;
        mem_addr = pc_value;
        mem_size = INSTR_WORD_BITS;
        if (mem_ack) begin
          pc_advance_en = 1'b1;
          state_d = (decoded.needs_imm32 || decoded.needs_imm64)
                  ? CORE_FETCH_IMM_HI : CORE_EXECUTE;
        end
      end

      CORE_FETCH_IMM_HI: begin
        mem_req  = 1'b1;
        mem_we_int   = 1'b0;
        mem_addr = pc_value;
        mem_size = INSTR_WORD_BITS;
        if (mem_ack) begin
          pc_advance_en = 1'b1;
          state_d = decoded.needs_imm64 ? CORE_FETCH_IMM_EXT_LO : CORE_EXECUTE;
        end
      end

      CORE_FETCH_IMM_EXT_LO: begin
        mem_req  = 1'b1;
        mem_we_int = 1'b0;
        mem_addr = pc_value;
        mem_size = INSTR_WORD_BITS;
        if (mem_ack) begin
          pc_advance_en = 1'b1;
          state_d = CORE_FETCH_IMM_EXT_HI;
        end
      end

      CORE_FETCH_IMM_EXT_HI: begin
        mem_req  = 1'b1;
        mem_we_int = 1'b0;
        mem_addr = pc_value;
        mem_size = INSTR_WORD_BITS;
        if (mem_ack) begin
          pc_advance_en = 1'b1;
          state_d = CORE_EXECUTE;
        end
      end

      CORE_EXECUTE: begin

        if (is_emu)
          state_d = run_emu_n_i ? CORE_WRITEBACK : CORE_EMU_HALT;
        else if (is_div)
          state_d = CORE_DIVIDE;
        else if (is_fill)
          state_d = array_resume ? CORE_ARRAY_RESUME1 : CORE_FILL_SETUP;
        else if (is_pblt)
          state_d = array_resume ? CORE_ARRAY_RESUME1 : CORE_PBLT_SETUP;
        else if (is_drav)

          state_d = CORE_DRAV_SETUP_WIN;
        else if (is_line)
          state_d = CORE_LINE_SETUP1;
        else if (pixt_xy_win)
          state_d = CORE_PIXT_SETUP_WIN;
        else
          state_d = decoded.needs_memory_op ? CORE_MEMORY : CORE_WRITEBACK;
      end

      CORE_DIVIDE: begin

        state_d = div_done ? CORE_WRITEBACK : CORE_DIVIDE;
      end

      CORE_FILL_SETUP: begin

        state_d = fill_empty                                  ? CORE_FETCH
                : (fill_win_en_q || fill_w2_q || fill_w1_q)   ? CORE_FILL_SETUP_WIN
                                                              : CORE_FILL;
      end

      CORE_FILL_SETUP_WIN: begin

        state_d = fill_w1_q                          ? CORE_FILL_WIN_HIT
                : (fill_w2_q && !fill_array_inside)  ? CORE_FILL_WIN_MISS
                : (fill_win_en_q && !fill_clip_hit)  ? CORE_FILL_WB
                                                     : CORE_FILL;
      end

      CORE_FILL_WIN_MISS: begin

        state_d = CORE_FETCH;
      end

      CORE_FILL_WIN_HIT: begin

        state_d = fill_array_hit ? CORE_FILL_W1_DYDX : CORE_FETCH;
      end

      CORE_FILL_W1_DYDX: begin
        state_d = CORE_FETCH;
      end

      CORE_DRAV_SETUP_WIN: begin

        state_d = (drav_w_q == 2'd0)
                ? CORE_DRAV
                : (((drav_w_q == 2'd2) || (drav_w_q == 2'd3))
                   && drav_in_window)
                ? CORE_DRAV : CORE_WRITEBACK;
      end

      CORE_PIXT_SETUP_WIN: begin

        state_d = (pixt_xy_m2m
                   && ((io_control[CTRL_W_HI:CTRL_W_LO] == 2'd1)
                       || !pixt_in_window_live))
                ? CORE_WRITEBACK : CORE_MEMORY;
      end

      CORE_DRAV: begin

        mem_req  = 1'b1;
        mem_addr = drav_linear_q;
        mem_size = io_psize[FIELD_SIZE_WIDTH-1:0];
        if (!drav_substep_q) begin
          mem_we_int = 1'b0;
        end else begin
          mem_we_int = 1'b1;
          mem_wdata  = pixel_ppop_merged;
        end
        if (mem_ack && drav_substep_q)
          state_d = CORE_WRITEBACK;
        else
          state_d = CORE_DRAV;
      end

      CORE_LINE_SETUP1: state_d = CORE_LINE_SETUP2;
      CORE_LINE_SETUP2: state_d = CORE_LINE_SETUP3;
      CORE_LINE_SETUP3:

        state_d = (line_count_q == '0) ? CORE_LINE_WB_D
                : line_win_en           ? CORE_LINE_SETUP_WIN : CORE_LINE_DRAW;
      CORE_LINE_SETUP_WIN: state_d = CORE_LINE_DRAW;

      CORE_LINE_DRAW: begin

        mem_req  = 1'b1;
        mem_addr = line_linear;
        mem_size = io_psize[FIELD_SIZE_WIDTH-1:0];
        if (!line_substep_q) begin
          mem_we_int = 1'b0;
        end else begin
          mem_we_int = 1'b1;
          mem_wdata  = pixel_ppop_merged;
        end
        if (mem_ack && line_substep_q) begin

          state_d = ((line_count_q == 32'd1) || line_abort)
                  ? CORE_LINE_WB_D : CORE_LINE_CKPT_D;
        end else begin
          state_d = CORE_LINE_DRAW;
        end
      end

      CORE_LINE_WB_D:     state_d = CORE_LINE_WB_DADDR;
      CORE_LINE_WB_DADDR: state_d = CORE_LINE_WB_COUNT;
      CORE_LINE_WB_COUNT: state_d = CORE_FETCH;
      CORE_LINE_CKPT_D:     state_d = CORE_LINE_CKPT_DADDR;
      CORE_LINE_CKPT_DADDR: state_d = CORE_LINE_CKPT_COUNT;
      CORE_LINE_CKPT_COUNT: begin
        state_d = int_take
                ? ((nmi_req && nmi_nmim) ? CORE_INT_VECTOR
                                         : CORE_INT_PUSH_PC)
                : CORE_LINE_DRAW;
      end

      CORE_FILL: begin

        mem_req   = 1'b1;
        mem_addr  = fill_addr_q;
        mem_size  = io_psize[FIELD_SIZE_WIDTH-1:0];
        if (!fill_substep_q) begin
          mem_we_int = 1'b0;
        end else begin
          mem_we_int = 1'b1;
          mem_wdata  = pixel_ppop_merged;
        end
        if (mem_ack && fill_substep_q) begin
          state_d = fill_done            ? CORE_FILL_WB
                  : fill_checkpoint_due  ? CORE_ARRAY_CKPT_B0
                                         : CORE_FILL;
        end else begin
          state_d = CORE_FILL;
        end
      end

      CORE_FILL_WB: begin

        state_d = CORE_FETCH;
      end

      CORE_PBLT_SETUP: begin

        state_d = pblt_empty                                  ? CORE_FETCH
                : decoded.blt_binary                          ? CORE_PBLT_SETUP2
                : (pblt_win_en_q || pblt_w2_q || pblt_w1_q)   ? CORE_PBLT_SETUP_WIN
                                                              : CORE_PBLT;
      end

      CORE_PBLT_SETUP2: begin

        state_d = (pblt_win_en_q || pblt_w2_q || pblt_w1_q) ? CORE_PBLT_SETUP_WIN
                                                            : CORE_PBLT;
      end

      CORE_PBLT_SETUP_WIN: begin

        state_d = CORE_PBLT_WIN_EVAL;
      end

      CORE_PBLT_WIN_EVAL: begin
        state_d = CORE_PBLT_WIN_OFFSETS;
      end

      CORE_PBLT_WIN_OFFSETS: begin
        state_d = CORE_PBLT_WIN_APPLY;
      end

      CORE_PBLT_WIN_APPLY: begin

        state_d = pblt_w1_q                         ? CORE_PBLT_WIN_HIT
                : (pblt_w2_q && !pblt_array_inside_q) ? CORE_PBLT_WIN_MISS
                : (pblt_win_en_q && !pblt_clip_hit_q) ? CORE_PBLT_WB2
                                                    : CORE_PBLT;
      end

      CORE_PBLT_WIN_MISS: begin

        state_d = CORE_FETCH;
      end

      CORE_PBLT_WIN_HIT: begin

        state_d = pblt_array_hit ? CORE_PBLT_W1_DYDX : CORE_FETCH;
      end

      CORE_PBLT_W1_DYDX: begin
        state_d = CORE_FETCH;
      end

      CORE_PBLT: begin

        mem_req   = 1'b1;
        mem_size  = io_psize[FIELD_SIZE_WIDTH-1:0];
        unique case (pblt_substep_q)
          2'd0: begin
            mem_we_int = 1'b0;
            mem_addr   = pblt_src_access_addr;
            if (decoded.blt_binary) mem_size = FIELD_SIZE_WIDTH'(1);
          end
          2'd1: begin
            mem_we_int = 1'b0;
            mem_addr   = pblt_dst_access_addr;
          end
          default: begin
            mem_we_int = 1'b1;
            mem_addr   = pblt_dst_access_addr;
            mem_wdata  = pixel_ppop_merged;
          end
        endcase
        if (mem_ack && pblt_substep_q == 2'd2) begin
          state_d = pblt_done            ? CORE_PBLT_WB
                  : pblt_checkpoint_due  ? CORE_ARRAY_CKPT_B0
                                         : CORE_PBLT;
        end else begin
          state_d = CORE_PBLT;
        end
      end

      CORE_PBLT_WB: begin

        state_d = CORE_PBLT_WB2;
      end

      CORE_PBLT_WB2: begin

        state_d = CORE_FETCH;
      end

      CORE_ARRAY_CKPT_B0:  state_d = CORE_ARRAY_CKPT_B2;
      CORE_ARRAY_CKPT_B2:  state_d = CORE_ARRAY_CKPT_B10;
      CORE_ARRAY_CKPT_B10: state_d = CORE_ARRAY_CKPT_B11;
      CORE_ARRAY_CKPT_B11: state_d = CORE_ARRAY_CKPT_B12;
      CORE_ARRAY_CKPT_B12: state_d = CORE_ARRAY_CKPT_B13;
      CORE_ARRAY_CKPT_B13: state_d = CORE_ARRAY_CKPT_B14;
      CORE_ARRAY_CKPT_B14: begin
        state_d = int_take
                ? ((nmi_req && nmi_nmim) ? CORE_INT_VECTOR
                                         : CORE_INT_PUSH_PC)
                : is_fill ? CORE_FILL : CORE_PBLT;
      end

      CORE_ARRAY_RESUME1: state_d = CORE_ARRAY_RESUME2;
      CORE_ARRAY_RESUME2: state_d = CORE_ARRAY_RESUME3;
      CORE_ARRAY_RESUME3: state_d = CORE_ARRAY_RESUME4;
      CORE_ARRAY_RESUME4: state_d = is_fill ? CORE_FILL : CORE_PBLT;

      CORE_MEMORY: begin

        unique case (decoded.iclass)
          INSTR_PUSHST: begin

            mem_req   = 1'b1;
            mem_we_int    = 1'b1;
            mem_addr  = alu_result;
            mem_size  = MEM_SIZE_32;
            mem_wdata = st_value;
          end
          INSTR_POPST: begin

            mem_req   = 1'b1;
            mem_we_int    = 1'b0;
            mem_addr  = rf_rs2_data;
            mem_size  = MEM_SIZE_32;
          end
          INSTR_CALL_RS,
          INSTR_CALLA,
          INSTR_CALLR: begin

            mem_req   = 1'b1;
            mem_we_int    = 1'b1;
            mem_addr  = alu_result;
            mem_size  = MEM_SIZE_32;
            mem_wdata = pc_value;
          end
          INSTR_RETS: begin

            mem_req   = 1'b1;
            mem_we_int    = 1'b0;
            mem_addr  = rf_rs2_data;
            mem_size  = MEM_SIZE_32;
          end
          INSTR_RETI: begin

            mem_req   = 1'b1;
            mem_we_int    = 1'b0;
            mem_size  = MEM_SIZE_32;
            mem_addr  = (mem_op_step == 2'd0)
                      ? rf_rs2_data
                      : (rf_rs2_data + WORD_BIT_SIZE);
          end
          INSTR_TRAP: begin

            mem_req   = 1'b1;
            mem_size  = MEM_SIZE_32;
            if (trap_skip_push) begin
              mem_we_int    = 1'b0;
              mem_addr  = TRAP_VECTOR_BASE;
            end else begin
              unique case (mem_op_step)
                2'd0: begin
                  mem_we_int    = 1'b1;
                  mem_addr  = rf_rs2_data - WORD_BIT_SIZE;
                  mem_wdata = pc_value;
                end
                2'd1: begin
                  mem_we_int    = 1'b1;
                  mem_addr  = rf_rs2_data - WORD_BIT_SIZE_2;
                  mem_wdata = st_value;
                end
                default: begin
                  mem_we_int    = 1'b0;

                  mem_addr  = TRAP_VECTOR_BASE
                            - ({{(ADDR_WIDTH-5){1'b0}}, decoded.k5} << 5);
                end
              endcase
            end
          end
          INSTR_MMTM: begin

            mem_req   = 1'b1;
            mem_we_int    = 1'b1;
            mem_addr  = mm_rp_q;
            mem_size  = MEM_SIZE_32;
            mem_wdata = rf_rs1_data;
          end
          INSTR_MMFM: begin

            mem_req   = 1'b1;
            mem_we_int    = 1'b0;
            mem_addr  = mm_rp_q;
            mem_size  = MEM_SIZE_32;
          end
          INSTR_MOVE_FIELD_STORE: begin

            mem_req   = 1'b1;
            mem_addr  = mv_addr_q;
            mem_size  = mv_fs;
            if (pixt_rmw && mem_op_step == 2'd0) begin
              mem_we_int = 1'b0;
            end else begin
              mem_we_int = 1'b1;
              mem_wdata  = pixt_rmw ? pixel_ppop_merged : mv_store_data_q;
            end
          end
          INSTR_MOVE_FIELD_LOAD: begin

            mem_req   = 1'b1;
            mem_we_int    = 1'b0;
            mem_addr  = mv_addr_q;
            mem_size  = mv_fs;
          end
          INSTR_MOVE_OFF_STORE: begin

            mem_req   = 1'b1;
            mem_we_int    = 1'b1;
            mem_addr  = rf_rs2_data + imm32;
            mem_size  = mv_fs;
            mem_wdata = rf_rs1_data;
          end
          INSTR_MOVE_OFF_LOAD: begin

            mem_req   = 1'b1;
            mem_we_int    = 1'b0;
            mem_addr  = rf_rs1_data + imm32;
            mem_size  = mv_fs;
          end
          INSTR_MOVE_ABS_STORE: begin

            mem_req   = 1'b1;
            mem_we_int    = 1'b1;
            mem_addr  = imm32;
            mem_size  = mv_fs;
            mem_wdata = rf_rs1_data;
          end
          INSTR_MOVE_ABS_LOAD: begin

            mem_req   = 1'b1;
            mem_we_int    = 1'b0;
            mem_addr  = imm32;
            mem_size  = mv_fs;
          end
          INSTR_MOVE_FIELD_M2M,
          INSTR_MOVE_OFF_M2M_PI,
          INSTR_MOVE_ABS_M2M_PI,
          INSTR_MOVB_OFF_M2M,
          INSTR_MOVB_ABS_M2M,
          INSTR_MOVE_OFF_M2M,
          INSTR_MOVE_ABS_M2M: begin

            mem_req   = 1'b1;
            mem_size  = mv_fs;
            if (mem_op_step == 2'd0) begin
              mem_we_int   = 1'b0;
              mem_addr = m2m_src_addr_q;
            end else if (pixt_m2m_rmw && mem_op_step == 2'd1) begin
              mem_we_int = 1'b0;
              mem_addr = m2m_dst_addr_q;
            end else begin
              mem_we_int   = 1'b1;
              mem_addr = m2m_dst_addr_q;
              mem_wdata = pixt_m2m ? pixel_ppop_merged : move_data_q;
            end
          end
          default: ;
        endcase
        if (mem_ack) begin

          unique case (decoded.iclass)
            INSTR_RETI: if (mem_op_step == 2'd1) state_d = CORE_WRITEBACK;
            INSTR_TRAP: if (trap_skip_push || mem_op_step == 2'd2)
                          state_d = CORE_WRITEBACK;
            INSTR_MMTM,
            INSTR_MMFM: if (mm_mask_will_be_empty) state_d = CORE_WRITEBACK;
            INSTR_MOVE_FIELD_M2M,
            INSTR_MOVE_OFF_M2M_PI,
            INSTR_MOVE_ABS_M2M_PI,
            INSTR_MOVB_OFF_M2M,
            INSTR_MOVB_ABS_M2M,
            INSTR_MOVE_OFF_M2M,
            INSTR_MOVE_ABS_M2M:
                        if (mem_op_step
                            == (pixt_m2m_rmw ? 2'd2 : 2'd1))
                          state_d = CORE_WRITEBACK;

            INSTR_MOVE_FIELD_STORE:
                        if (!pixt_rmw || mem_op_step == 2'd1) state_d = CORE_WRITEBACK;
            default:    state_d = CORE_WRITEBACK;
          endcase
        end
      end

      CORE_WRITEBACK: begin

        state_d = pair_second_pass ? CORE_WRITEBACK : CORE_FETCH;
      end

      CORE_EMU_HALT: begin

        state_d = run_emu_n_i ? CORE_FETCH : CORE_EMU_HALT;
      end

      CORE_RESET_HALT: begin

        state_d = io_hlt ? CORE_RESET_HALT : CORE_RESET;
      end

      CORE_HOST_HALT: begin

        state_d = io_hlt ? CORE_HOST_HALT : CORE_FETCH;
      end

      default: begin

        state_d = CORE_RESET;
      end
    endcase
  end

  assign state_o          = state_q;
  assign pc_o             = pc_value;
  assign instr_word_o     = instr_word_q;
  assign illegal_opcode_o = illegal_q;
  assign dbg_die_o        = io_intpend[10];
  assign emua_n_o         = !((state_q == CORE_EXECUTE && is_emu)
                           || (state_q == CORE_EMU_HALT));

`ifdef TMS34010_GFX_TRACE

  bit     gfxtrace_en;
  longint gfxtrace_from;
  initial begin
    gfxtrace_en = $test$plusargs("gfxtrace");
    if (!$value$plusargs("gfxfrom=%d", gfxtrace_from)) gfxtrace_from = 0;
  end
  always @(posedge clk) if (gfxtrace_en && $time >= gfxtrace_from) begin
    if (state_q == CORE_FILL_SETUP_WIN)
      $display("  [gfx] t=%0t pc=%h FILL  daddr=%h dx=%0d dy=%0d wstart=%h wend=%h W=%0d xy=%0d color=%h",
               $time, pc_value, fill_daddr_raw_q, fill_dx_q, fill_dy_q, rf_rs1_data, rf_rs2_data,
               io_control[CTRL_W_HI:CTRL_W_LO], fill_is_xy, fill_color_q);
    if (state_q == CORE_PBLT_SETUP_WIN)
      $display("  [gfx] t=%0t pc=%h PBLT  daddr=%h dx=%0d dy=%0d wstart=%h wend=%h W=%0d bin=%0d",
               $time, pc_value, pblt_dst_xy_raw_q, pblt_dx_q, pblt_dy_q, rf_rs1_data, rf_rs2_data,
               io_control[CTRL_W_HI:CTRL_W_LO], decoded.blt_binary);
    if (state_q == CORE_LINE_SETUP_WIN || state_q == CORE_DRAV_SETUP_WIN)
      $display("  [gfx] t=%0t pc=%h %s wstart=%h wend=%h W=%0d", $time, pc_value,
               (state_q == CORE_LINE_SETUP_WIN) ? "LINE" : "DRAV", rf_rs1_data, rf_rs2_data,
               io_control[CTRL_W_HI:CTRL_W_LO]);
    if (state_q == CORE_ARRAY_RESUME1)
      $display("  [gfx] t=%0t pc=%h RESUME fill=%0d pblt=%0d", $time, pc_value, is_fill, is_pblt);
  end
`endif

endmodule : tms34010_core
`default_nettype wire
