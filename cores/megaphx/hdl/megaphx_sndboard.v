`default_nettype none

module megaphx_sndboard #(
    parameter DIV_Z80 = 6
)(
    input  wire        rst,
    input  wire        clk,

    input  wire        cmd_wr_i,
    input  wire [7:0]  cmd_data_i,
    output wire [7:0]  status_o,

    output wire [12:0] zrom_addr_o,
    input  wire [7:0]  zrom_data_i,

    output wire [17:0] smp_addr_o,
    output wire        smp_cs_o,
    input  wire [7:0]  smp_data_i,
    input  wire        smp_ok_i,

    output wire signed [15:0] snd_o
);

    localparam CW = $clog2(2*DIV_Z80);
    reg [CW-1:0] cnt;
    always @(posedge clk) begin
        if (rst || cnt == 2*DIV_Z80-1) cnt <= {CW{1'b0}};
        else                           cnt <= cnt + 1'b1;
    end
    wire cen_z80 = (cnt == 0) | (cnt == DIV_Z80);
    wire cen_ctc = (cnt == 0);

    wire        m1_n, mreq_n, iorq_n, rd_n, wr_n, rfsh_n, halt_n, busak_n;
    wire [15:0] A;
    wire [7:0]  cpu_dout;
    reg  [7:0]  cpu_din;
    wire        cpu_cen, int_n;

    jtframe_z80_romwait u_cpu(
        .rst_n   ( ~rst      ),
        .clk     ( clk       ),
        .cen     ( cen_z80   ),
        .cpu_cen ( cpu_cen   ),
        .int_n   ( int_n     ),
        .nmi_n   ( 1'b1      ),
        .busrq_n ( 1'b1      ),
        .m1_n    ( m1_n      ),
        .mreq_n  ( mreq_n    ),
        .iorq_n  ( iorq_n    ),
        .rd_n    ( rd_n      ),
        .wr_n    ( wr_n      ),
        .rfsh_n  ( rfsh_n    ),
        .halt_n  ( halt_n    ),
        .busak_n ( busak_n   ),
        .A       ( A         ),
        .din     ( cpu_din   ),
        .dout    ( cpu_dout  ),
        .rom_cs  ( smp_cs_o  ),
        .rom_ok  ( smp_ok_i  )
    );

    wire mem_wr   = ~mreq_n & ~wr_n;
    wire io_rd    = ~iorq_n & ~rd_n & m1_n;
    wire io_wr    = ~iorq_n & ~wr_n & m1_n;

    wire sel_rom  = (A[15:13] == 3'b000);
    wire sel_ram  = (A[15:14] == 2'b01);
    wire sel_smp  = A[15];
    assign smp_cs_o = ~mreq_n & sel_smp;

    assign zrom_addr_o = A[12:0];
    wire [7:0] rom_q = zrom_data_i;

    reg [7:0] ram [0:16383];
    reg [7:0] ram_q;
    always @(posedge clk) begin
        if (mem_wr & sel_ram) ram[A[13:0]] <= cpu_dout;
        ram_q <= ram[A[13:0]];
    end

    reg [2:0] soundbank [0:3];
    reg [2:0] act_bank;
    always @(posedge clk) begin
        if (rst) act_bank <= 3'd0;
        else if (~mreq_n & ~rd_n & sel_rom & (A[12:0] == 13'h0020 || A[12:0] == 13'h0022 ||
                                             A[12:0] == 13'h0024 || A[12:0] == 13'h0026))
            act_bank <= soundbank[A[2:1]];
    end
    assign smp_addr_o = {act_bank, A[14:0]};

    reg [7:0] sounddata, soundback;
    reg       soundsent;
    assign status_o = soundback;

    wire port_sent_rd = io_rd & (A[7:0] == 8'h31);
    reg  port_sent_rd_q;
    wire port_sent_rd_end = port_sent_rd_q & ~port_sent_rd;

    always @(posedge clk) begin
        if (rst) begin
            sounddata <= 8'h00; soundback <= 8'h00; soundsent <= 1'b0; port_sent_rd_q <= 1'b0;
        end else begin
            port_sent_rd_q <= port_sent_rd;
            if (port_sent_rd_end) soundsent <= 1'b0;
            if (cmd_wr_i) begin sounddata <= cmd_data_i; soundsent <= 1'b1; end
            if (io_wr && A[7:0] == 8'h30) soundback <= cpu_dout;
        end
    end

    reg signed [7:0] dac [0:3];
    reg        [7:0] vol [0:3];
    always @(posedge clk) begin
        if (rst) begin
            dac[0] <= 0; dac[1] <= 0; dac[2] <= 0; dac[3] <= 0;
            vol[0] <= 0; vol[1] <= 0; vol[2] <= 0; vol[3] <= 0;
            soundbank[0] <= 0; soundbank[1] <= 0; soundbank[2] <= 0; soundbank[3] <= 0;
        end else if (io_wr) begin
            if (A[7:3] == 5'b00000) begin
                if (A[0]) vol[A[2:1]] <= cpu_dout;
                else      dac[A[2:1]] <= cpu_dout;
            end
            if (A[7:2] == 6'b000100) soundbank[A[1:0]] <= cpu_dout[2:0];
        end
    end

    wire signed [17:0] p0 = dac[0] * $signed({1'b0, vol[0]});
    wire signed [17:0] p1 = dac[1] * $signed({1'b0, vol[1]});
    wire signed [17:0] p2 = dac[2] * $signed({1'b0, vol[2]});
    wire signed [17:0] p3 = dac[3] * $signed({1'b0, vol[3]});
    wire signed [17:0] psum = p0 + p1 + p2 + p3;
    assign snd_o = psum[17:2];

    wire [7:0] ctc_dout, ctc_vec;
    wire       ctc_vec_oe;
    megaphx_z80ctc u_ctc(
        .rst(rst), .clk(clk), .cen(cen_ctc),
        .io_wr_i(io_wr & (A[7:2] == 6'b001000)), .io_ch_i(A[1:0]), .io_din_i(cpu_dout),
        .io_dout_o(ctc_dout),
        .m1_n_i(m1_n), .iorq_n_i(iorq_n), .mreq_n_i(mreq_n), .rd_n_i(rd_n),
        .cpu_din_i(cpu_din),
        .int_n_o(int_n), .vec_oe_o(ctc_vec_oe), .vec_o(ctc_vec)
    );

    always @(*) begin
        cpu_din = 8'hFF;
        if (ctc_vec_oe)                          cpu_din = ctc_vec;
        else if (~iorq_n) begin
            case (A[7:0])
                8'h20, 8'h21, 8'h22, 8'h23:      cpu_din = ctc_dout;
                8'h30:                           cpu_din = sounddata;
                8'h31:                           cpu_din = soundsent ? 8'hFF : 8'h00;
                default:                         cpu_din = 8'hFF;
            endcase
        end else if (~mreq_n) begin
            if (sel_rom)      cpu_din = rom_q;
            else if (sel_ram) cpu_din = ram_q;
            else if (sel_smp) cpu_din = smp_data_i;
        end
    end
endmodule
