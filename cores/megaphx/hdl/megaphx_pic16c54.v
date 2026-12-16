`default_nettype none

module megaphx_pic16c54 #(

    parameter ROM_FILE = "megaphx_pic16c54_rom.hex"
)(
    input   wire        clk,
    input   wire        cen,
    input   wire        rst,

    input   wire [3:0]  porta_i,
    output  wire [3:0]  porta_o,
    output  wire [3:0]  porta_oe,

    input   wire [7:0]  portb_i,
    output  wire [7:0]  portb_o,
    output  wire [7:0]  portb_oe,

    output  wire         porta_rd_pulse_o,

    output  wire [8:0]  dbg_pc_o,
    output  wire        dbg_illegal_o
);

    reg [11:0] rom [0:511];
    generate if (ROM_FILE != "") begin : g_rom_init
        initial $readmemh(ROM_FILE, rom);
    end endgenerate

    reg [7:0] genram [0:31];
    integer gi;
    initial for (gi = 0; gi <= 31; gi = gi + 1) genram[gi] = 8'h00;

    reg [8:0] pc;
    reg [8:0] stack0, stack1;
    reg [7:0] w;
    reg [7:0] status;
    reg [4:0] fsr;
    reg [5:0] option_r;
    reg [7:0] tmr0;
    reg [7:0] prescaler;
    reg [1:0] delay_timer;
    reg [3:0] porta_tris;
    reg [7:0] portb_tris;
    reg [3:0] porta_data;
    reg [7:0] portb_data;
    reg       sleeping;

    assign porta_oe = ~porta_tris;
    assign porta_o  = porta_data;
    assign portb_oe = ~portb_tris;
    assign portb_o  = portb_data;

    assign dbg_pc_o = pc;

    wire [11:0] opcode  = rom[pc];
    wire [7:0]  op_hi   = opcode[11:4];
    wire [3:0]  op_lo   = opcode[3:0];
    wire [4:0]  f_addr  = opcode[4:0];
    wire        d_bit   = opcode[5];
    wire [2:0]  bitpos  = opcode[7:5];
    wire [7:0]  lit8    = opcode[7:0];
    wire [8:0]  goto9   = opcode[8:0];

    wire [4:0] eff_addr = (f_addr == 5'd0) ? fsr : f_addr;

    wire [8:0] pc_plus1 = pc + 9'd1;

    reg [7:0] reg_rd;
    reg [3:0] porta_masked;
    reg [7:0] portb_masked;
    always @(*) begin
        porta_masked = (porta_i & porta_tris) | (~porta_tris & porta_data);
        portb_masked = (portb_i & portb_tris) | (~portb_tris & portb_data);
        case (eff_addr)
            5'd0:  reg_rd = 8'h00;
            5'd1:  reg_rd = tmr0;
            5'd2:  reg_rd = pc_plus1[7:0];
            5'd3:  reg_rd = status;
            5'd4:  reg_rd = {3'b111, fsr};
            5'd5:  reg_rd = {4'b0000, porta_masked};
            5'd6:  reg_rd = portb_masked;
            default: reg_rd = genram[eff_addr];
        endcase
    end

    localparam [5:0]
        OP_NOP=0, OP_ILLEGAL=1, OP_MOVWF=2, OP_CLRW=3, OP_CLRF=4, OP_SUBWF=5,
        OP_DECF=6, OP_IORWF=7, OP_ANDWF=8, OP_XORWF=9, OP_ADDWF=10, OP_MOVF=11,
        OP_COMF=12, OP_INCF=13, OP_DECFSZ=14, OP_RRF=15, OP_RLF=16, OP_SWAPF=17,
        OP_INCFSZ=18, OP_BCF=19, OP_BSF=20, OP_BTFSC=21, OP_BTFSS=22,
        OP_RETLW=23, OP_CALL=24, OP_GOTO=25, OP_MOVLW=26, OP_IORLW=27,
        OP_ANDLW=28, OP_XORLW=29, OP_OPTION=30, OP_SLEEP=31, OP_CLRWDT=32,
        OP_TRIS5=33, OP_TRIS6=34, OP_TRIS7=35;

    reg [5:0] op;
    always @(*) begin
        if (op_hi == 8'h00) begin
            case (op_lo)
                4'h0: op = OP_NOP;
                4'h2: op = OP_OPTION;
                4'h3: op = OP_SLEEP;
                4'h4: op = OP_CLRWDT;
                4'h5: op = OP_TRIS5;
                4'h6: op = OP_TRIS6;
                4'h7: op = OP_TRIS7;
                default: op = OP_ILLEGAL;
            endcase
        end
        else if (op_hi == 8'h01)                       op = OP_ILLEGAL;
        else if (op_hi >= 8'h02 && op_hi <= 8'h03)      op = OP_MOVWF;
        else if (op_hi == 8'h04)                        op = OP_CLRW;
        else if (op_hi == 8'h05)                        op = OP_ILLEGAL;
        else if (op_hi >= 8'h06 && op_hi <= 8'h07)      op = OP_CLRF;
        else if (op_hi >= 8'h08 && op_hi <= 8'h0B)      op = OP_SUBWF;
        else if (op_hi >= 8'h0C && op_hi <= 8'h0F)      op = OP_DECF;
        else if (op_hi >= 8'h10 && op_hi <= 8'h13)      op = OP_IORWF;
        else if (op_hi >= 8'h14 && op_hi <= 8'h17)      op = OP_ANDWF;
        else if (op_hi >= 8'h18 && op_hi <= 8'h1B)      op = OP_XORWF;
        else if (op_hi >= 8'h1C && op_hi <= 8'h1F)      op = OP_ADDWF;
        else if (op_hi >= 8'h20 && op_hi <= 8'h23)      op = OP_MOVF;
        else if (op_hi >= 8'h24 && op_hi <= 8'h27)      op = OP_COMF;
        else if (op_hi >= 8'h28 && op_hi <= 8'h2B)      op = OP_INCF;
        else if (op_hi >= 8'h2C && op_hi <= 8'h2F)      op = OP_DECFSZ;
        else if (op_hi >= 8'h30 && op_hi <= 8'h33)      op = OP_RRF;
        else if (op_hi >= 8'h34 && op_hi <= 8'h37)      op = OP_RLF;
        else if (op_hi >= 8'h38 && op_hi <= 8'h3B)      op = OP_SWAPF;
        else if (op_hi >= 8'h3C && op_hi <= 8'h3F)      op = OP_INCFSZ;
        else if (op_hi >= 8'h40 && op_hi <= 8'h4F)      op = OP_BCF;
        else if (op_hi >= 8'h50 && op_hi <= 8'h5F)      op = OP_BSF;
        else if (op_hi >= 8'h60 && op_hi <= 8'h6F)      op = OP_BTFSC;
        else if (op_hi >= 8'h70 && op_hi <= 8'h7F)      op = OP_BTFSS;
        else if (op_hi >= 8'h80 && op_hi <= 8'h8F)      op = OP_RETLW;
        else if (op_hi >= 8'h90 && op_hi <= 8'h9F)      op = OP_CALL;
        else if (op_hi >= 8'hA0 && op_hi <= 8'hBF)      op = OP_GOTO;
        else if (op_hi >= 8'hC0 && op_hi <= 8'hCF)      op = OP_MOVLW;
        else if (op_hi >= 8'hD0 && op_hi <= 8'hDF)      op = OP_IORLW;
        else if (op_hi >= 8'hE0 && op_hi <= 8'hEF)      op = OP_ANDLW;
        else                                             op = OP_XORLW;
    end

    reg reads_regfile;
    always @(*) begin
        case (op)
            OP_SUBWF, OP_DECF, OP_IORWF, OP_ANDWF, OP_XORWF, OP_ADDWF, OP_MOVF,
            OP_COMF, OP_INCF, OP_DECFSZ, OP_RRF, OP_RLF, OP_SWAPF, OP_INCFSZ,
            OP_BCF, OP_BSF, OP_BTFSC, OP_BTFSS: reads_regfile = 1'b1;
            default: reads_regfile = 1'b0;
        endcase
    end
    assign porta_rd_pulse_o = reads_regfile & (eff_addr == 5'd5);

    reg [7:0] alu;
    reg       alu_c, alu_dc, alu_z;
    reg       flag_mode_zero, flag_mode_add, flag_mode_sub;
    reg       wants_write;
    reg       write_to_w;
    reg       skip_next;
    reg       is_goto, is_call, is_retlw;
    reg       is_clrw, is_clrf_z;
    reg       is_option, is_tris5, is_tris6;
    reg       is_sleep, is_clrwdt;
    reg       illegal_pulse;

    always @(*) begin
        alu = 8'h00; alu_c = 1'b0; alu_dc = 1'b0; alu_z = 1'b0;
        flag_mode_zero = 1'b0; flag_mode_add = 1'b0; flag_mode_sub = 1'b0;
        wants_write = 1'b0; write_to_w = 1'b0; skip_next = 1'b0;
        is_goto = 1'b0; is_call = 1'b0; is_retlw = 1'b0;
        is_clrw = 1'b0; is_clrf_z = 1'b0;
        is_option = 1'b0; is_tris5 = 1'b0; is_tris6 = 1'b0;
        is_sleep = 1'b0; is_clrwdt = 1'b0;
        illegal_pulse = 1'b0;

        case (op)
            OP_NOP: ;

            OP_ILLEGAL, OP_TRIS7: illegal_pulse = 1'b1;

            OP_MOVWF: begin alu = w; wants_write = 1'b1; end

            OP_CLRW: begin is_clrw = 1'b1; end

            OP_CLRF: begin alu = 8'h00; wants_write = 1'b1; is_clrf_z = 1'b1; end

            OP_SUBWF: begin
                alu = reg_rd - w;
                flag_mode_sub = 1'b1;
                wants_write = 1'b1; write_to_w = ~d_bit;
            end

            OP_DECF: begin alu = reg_rd - 8'h01; flag_mode_zero = 1'b1; wants_write = 1'b1; write_to_w = ~d_bit; end

            OP_IORWF: begin alu = reg_rd | w; flag_mode_zero = 1'b1; wants_write = 1'b1; write_to_w = ~d_bit; end
            OP_ANDWF: begin alu = reg_rd & w; flag_mode_zero = 1'b1; wants_write = 1'b1; write_to_w = ~d_bit; end
            OP_XORWF: begin alu = reg_rd ^ w; flag_mode_zero = 1'b1; wants_write = 1'b1; write_to_w = ~d_bit; end

            OP_ADDWF: begin
                alu = reg_rd + w;
                flag_mode_add = 1'b1;
                wants_write = 1'b1; write_to_w = ~d_bit;
            end

            OP_MOVF:  begin alu = reg_rd; flag_mode_zero = 1'b1; wants_write = 1'b1; write_to_w = ~d_bit; end
            OP_COMF:  begin alu = ~reg_rd; flag_mode_zero = 1'b1; wants_write = 1'b1; write_to_w = ~d_bit; end
            OP_INCF:  begin alu = reg_rd + 8'h01; flag_mode_zero = 1'b1; wants_write = 1'b1; write_to_w = ~d_bit; end

            OP_DECFSZ: begin
                alu = reg_rd - 8'h01;
                wants_write = 1'b1; write_to_w = ~d_bit;
                skip_next = (alu == 8'h00);
            end

            OP_RRF: begin
                alu = {status[0], reg_rd[7:1]};
                alu_c = reg_rd[0];
                wants_write = 1'b1; write_to_w = ~d_bit;
            end
            OP_RLF: begin
                alu = {reg_rd[6:0], status[0]};
                alu_c = reg_rd[7];
                wants_write = 1'b1; write_to_w = ~d_bit;
            end

            OP_SWAPF: begin alu = {reg_rd[3:0], reg_rd[7:4]}; wants_write = 1'b1; write_to_w = ~d_bit; end

            OP_INCFSZ: begin
                alu = reg_rd + 8'h01;
                wants_write = 1'b1; write_to_w = ~d_bit;
                skip_next = (alu == 8'h00);
            end

            OP_BCF: begin alu = reg_rd & ~(8'h01 << bitpos); wants_write = 1'b1; end
            OP_BSF: begin alu = reg_rd | (8'h01 << bitpos);  wants_write = 1'b1; end

            OP_BTFSC: begin skip_next = ~reg_rd[bitpos]; end
            OP_BTFSS: begin skip_next =  reg_rd[bitpos]; end

            OP_RETLW: begin alu = lit8; is_retlw = 1'b1; end

            OP_CALL: begin is_call = 1'b1; end

            OP_GOTO: begin is_goto = 1'b1; end

            OP_MOVLW: begin alu = lit8; wants_write = 1'b1; write_to_w = 1'b1; end
            OP_IORLW: begin alu = w | lit8; flag_mode_zero = 1'b1; wants_write = 1'b1; write_to_w = 1'b1; end
            OP_ANDLW: begin alu = w & lit8; flag_mode_zero = 1'b1; wants_write = 1'b1; write_to_w = 1'b1; end
            OP_XORLW: begin alu = w ^ lit8; flag_mode_zero = 1'b1; wants_write = 1'b1; write_to_w = 1'b1; end

            OP_OPTION: is_option = 1'b1;
            OP_TRIS5:  is_tris5  = 1'b1;
            OP_TRIS6:  is_tris6  = 1'b1;

            OP_SLEEP:  is_sleep  = 1'b1;
            OP_CLRWDT: is_clrwdt = 1'b1;

            default: ;
        endcase

        alu_z = (alu == 8'h00);
        if (flag_mode_add) begin
            alu_c  = (reg_rd > alu);
            alu_dc = (reg_rd[3:0] > alu[3:0]);
        end
        else if (flag_mode_sub) begin
            alu_c  = ~(reg_rd < alu);
            alu_dc = ~(reg_rd[3:0] < alu[3:0]);
        end
    end

    reg        pcl_side_effect;
    reg [8:0]  pcl_side_effect_val;
    reg        genram_we;
    reg [4:0]  genram_waddr;
    reg [7:0]  genram_wdata;
    reg [7:0]  status_next;
    reg [4:0]  fsr_next;
    reg [7:0]  tmr0_next;
    reg [1:0]  delay_timer_next;
    reg        tmr0_write_clears_prescaler;
    reg [3:0]  porta_data_next;
    reg [7:0]  portb_data_next;

    always @(*) begin
        pcl_side_effect = 1'b0; pcl_side_effect_val = 9'd0;
        genram_we = 1'b0; genram_waddr = 5'd0; genram_wdata = 8'h00;
        status_next = status; fsr_next = fsr;
        tmr0_next = tmr0; delay_timer_next = delay_timer;
        tmr0_write_clears_prescaler = 1'b0;
        porta_data_next = porta_data; portb_data_next = portb_data;

        if (wants_write && !write_to_w) begin
            case (eff_addr)
                5'd0: ;
                5'd1: begin
                    tmr0_next = alu;
                    delay_timer_next = 2'd2;
                    tmr0_write_clears_prescaler = 1'b1;
                end
                5'd2: begin pcl_side_effect = 1'b1; pcl_side_effect_val = {1'b0, alu}; end
                5'd3: begin status_next[7:5] = alu[7:5]; status_next[2:0] = alu[2:0]; end
                5'd4: fsr_next = alu[4:0];
                5'd5: porta_data_next = alu[3:0];
                5'd6: portb_data_next = alu;
                default: begin genram_we = 1'b1; genram_waddr = eff_addr; genram_wdata = alu; end
            endcase
        end

        if (is_clrw || is_clrf_z) status_next[2] = 1'b1;

        if (flag_mode_zero || flag_mode_add || flag_mode_sub) status_next[2] = alu_z;
        if (flag_mode_add || flag_mode_sub) begin
            status_next[1] = alu_dc;
            status_next[0] = alu_c;
        end
        if (op == OP_RRF || op == OP_RLF) status_next[0] = alu_c;

        if (is_clrwdt) begin status_next[4] = 1'b1; status_next[3] = 1'b1; end
        if (is_sleep)  begin status_next[4] = 1'b1; status_next[3] = 1'b0; end
    end

    wire [8:0] call_target = {1'b0, lit8};
    wire [8:0] goto_target = goto9;

    reg [8:0] pc_stage1, pc_next;
    reg [8:0] stack0_next, stack1_next;

    always @(*) begin
        pc_stage1 = pc_plus1;
        if (pcl_side_effect) pc_stage1 = pcl_side_effect_val;

        if (is_goto)       pc_next = goto_target;
        else if (is_call)  pc_next = call_target;
        else if (is_retlw) pc_next = stack1;
        else if (skip_next) pc_next = pc_stage1 + 9'd1;
        else                pc_next = pc_stage1;

        stack0_next = stack0;
        stack1_next = stack1;
        if (is_call) begin
            stack0_next = stack1;
            stack1_next = pc_plus1;
        end
        else if (is_retlw) begin
            stack1_next = stack0;
        end
    end

    reg [7:0] w_next;
    always @(*) begin
        w_next = w;
        if (is_clrw)            w_next = 8'h00;
        else if (is_retlw)      w_next = lit8;
        else if (wants_write && write_to_w) w_next = alu;
    end

    reg [5:0] option_next;
    always @(*) begin
        option_next = option_r;
        if (is_option) option_next = w[5:0];
    end

    reg [3:0] porta_tris_next;
    reg [7:0] portb_tris_next;
    always @(*) begin
        porta_tris_next = porta_tris;
        portb_tris_next = portb_tris;
        if (is_tris5) porta_tris_next = w[3:0];
        if (is_tris6) portb_tris_next = w;
    end

    wire        opt_t0cs = option_r[5];
    wire        opt_psa  = option_r[3];
    wire [2:0]  opt_ps   = option_r[2:0];

    reg [7:0] prescaler_next;
    always @(*) begin
        prescaler_next = prescaler;
        if (tmr0_write_clears_prescaler && !opt_psa)
            prescaler_next = 8'h00;
        else if (delay_timer == 2'd0 && !opt_t0cs) begin

            if (!opt_psa) begin
                if (prescaler + 8'h01 >= (8'h02 << opt_ps))
                    prescaler_next = 8'h00;
                else
                    prescaler_next = prescaler + 8'h01;
            end
        end
    end

    reg [7:0] tmr0_next2;
    always @(*) begin
        tmr0_next2 = tmr0_next;
        if (!tmr0_write_clears_prescaler && delay_timer == 2'd0 && !opt_t0cs) begin
            if (opt_psa)
                tmr0_next2 = tmr0 + 8'h01;
            else if ((prescaler + 8'h01) >= (8'h02 << opt_ps))
                tmr0_next2 = tmr0 + 8'h01;
        end
    end

    reg [1:0] delay_timer_next2;
    always @(*) begin
        delay_timer_next2 = delay_timer_next;
        if (!tmr0_write_clears_prescaler && delay_timer != 2'd0)
            delay_timer_next2 = delay_timer - 2'd1;
    end

    always @(posedge clk) begin
        if (rst) begin
            pc          <= 9'h1FF;
            stack0      <= 9'd0;
            stack1      <= 9'd0;
            w           <= 8'h00;
            status      <= 8'h18;
            fsr         <= 5'd0;
            option_r    <= 6'h3F;
            tmr0        <= 8'h00;
            prescaler   <= 8'h00;
            delay_timer <= 2'd0;
            porta_tris  <= 4'hF;
            portb_tris  <= 8'hFF;
            porta_data  <= 4'h0;
            portb_data  <= 8'h00;
            sleeping    <= 1'b0;
        end
        else if (cen) begin
            if (!sleeping) begin
                pc          <= pc_next;
                stack0      <= stack0_next;
                stack1      <= stack1_next;
                w           <= w_next;
                status      <= status_next;
                fsr         <= fsr_next;
                option_r    <= option_next;
                tmr0        <= tmr0_next2;
                prescaler   <= prescaler_next;
                delay_timer <= delay_timer_next2;
                porta_tris  <= porta_tris_next;
                portb_tris  <= portb_tris_next;
                porta_data  <= porta_data_next;
                portb_data  <= portb_data_next;
                if (genram_we) genram[genram_waddr] <= genram_wdata;
                if (is_sleep)  sleeping <= 1'b1;
            end

        end
    end

    reg dbg_illegal_q;
    always @(posedge clk) begin
        if (rst) dbg_illegal_q <= 1'b0;
        else if (cen) dbg_illegal_q <= (!sleeping) & illegal_pulse;
        else dbg_illegal_q <= 1'b0;
    end
    assign dbg_illegal_o = dbg_illegal_q;

endmodule
`default_nettype wire
