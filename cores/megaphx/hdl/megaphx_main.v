`default_nettype none

module megaphx_main(
    input   wire        rst,
    input   wire        clk,

    output  wire [17:1] main_addr,
    output  wire        main_cs,
    input   wire [15:0] main_data,
    input   wire        main_ok,

    output  wire [19:1] data_addr,
    output  wire        data_cs,
    input   wire [15:0] data_data,
    input   wire        data_ok,

    output  wire         tms_hcs_n_o,
    output  wire         tms_host_req_o,
    output  wire         tms_host_we_o,
    output  wire [1:0]   tms_host_reg_o,
    output  wire [1:0]   tms_host_be_o,
    output  wire [15:0]  tms_host_wdata_o,
    input   wire [15:0]  tms_host_rdata_i,
    input   wire         tms_host_ack_i,
    input   wire         tms_host_busy_i,
    input   wire         tms_hint_n_i,

    input   wire         start1_i,
    input   wire         start2_i,
    input   wire  [7:0]  dsw1_i,
    input   wire  [7:0]  dsw2_i,
    input   wire  [7:0]  p1_i,
    input   wire  [7:0]  p2_i,

    output  wire [12:0]  zrom_addr,
    input   wire [7:0]   zrom_data,

    output  wire [17:0]  smp_addr,
    output  wire         smp_cs,
    input   wire [7:0]   smp_data,
    input   wire         smp_ok,
    output  wire signed [15:0] snd_o,

    output  wire [23:1] cpu_addr_dbg
);

    wire [23:1] eab;
    wire        ASn, LDSn, UDSn, eRWn;
    wire [15:0] oEdb;
    reg  [15:0] iEdb;
    wire        DTACKn;
    reg         VPAn;
    wire        FC0, FC1, FC2;
    wire [2:0]  fc = {FC2, FC1, FC0};
    wire        cpu_cen, cpu_cenb;

    reg hint_n_q1, hint_n_q2;
    always @(posedge clk) begin
        if (rst) begin
            hint_n_q1 <= 1'b1;
            hint_n_q2 <= 1'b1;
        end else begin
            hint_n_q1 <= tms_hint_n_i;
            hint_n_q2 <= hint_n_q1;
        end
    end
    wire irq_pending = ~hint_n_q2;
    wire IPL2n = ~irq_pending;

    fx68k u_cpu(
        .clk(clk), .HALTn(1'b1),
        .extReset(rst), .pwrUp(rst),
        .enPhi1(cpu_cen), .enPhi2(cpu_cenb),
        .eRWn(eRWn), .ASn(ASn), .LDSn(LDSn), .UDSn(UDSn),
        .E(), .VMAn(), .FC0(FC0), .FC1(FC1), .FC2(FC2),
        .BGn(), .oRESETn(), .oHALTEDn(),
        .DTACKn(DTACKn), .VPAn(VPAn), .BERRn(1'b1),
        .BRn(1'b1), .BGACKn(1'b1),
        .IPL0n(1'b1), .IPL1n(1'b1), .IPL2n(IPL2n),
        .iEdb(iEdb), .oEdb(oEdb), .eab(eab)
    );

    wire [23:0] addr  = {eab, 1'b0};
    wire        uds   = ~UDSn;
    wire        lds   = ~LDSn;
    wire        rw_rd = eRWn;
    wire        we    = ~rw_rd;
    assign cpu_addr_dbg = eab;

    always @(posedge clk) VPAn <= (fc == 3'd7) ? 1'b0 : 1'b1;

    wire cs_bootrom_hi, cs_bootrom_lo, cs_data, cs_tms;
    wire cs_snd_cmd_w, cs_snd_stat_r, cs_ppi, cs_ram, cs_unmapped_lo;
    wire boot_active;

    megaphx_addr_decode u_decode(
        .rst(rst), .clk(clk), .cpu_cen(cpu_cen),
        .addr(eab), .lds(lds),
        .boot_active_o(boot_active),
        .cs_bootrom_hi_o(cs_bootrom_hi), .cs_bootrom_lo_o(cs_bootrom_lo),
        .cs_data_o(cs_data), .cs_tms_o(cs_tms),
        .cs_snd_cmd_w_o(cs_snd_cmd_w), .cs_snd_stat_r_o(cs_snd_stat_r),
        .cs_ppi_o(cs_ppi), .cs_ram_o(cs_ram), .cs_unmapped_lo_o(cs_unmapped_lo)
    );

    assign main_addr = addr[17:1];
    assign main_cs   = cs_bootrom_hi | cs_bootrom_lo;
    assign data_addr = addr[19:1];
    assign data_cs   = cs_data;

    wire [15:0] ram_rd;
    wire        ram_we = cs_ram & we & (uds | lds);
    jtframe_ram16 #(.AW(15)) u_mainram(
        .clk  ( clk                     ),
        .data ( oEdb                    ),
        .addr ( addr[15:1]              ),
        .we   ( {2{ram_we}} & {uds, lds} ),
        .q    ( ram_rd                  )
    );

    assign tms_hcs_n_o     = 1'b1;
    assign tms_host_req_o  = cs_tms & ~ASn & (uds | lds);
    assign tms_host_we_o   = we;
    assign tms_host_reg_o  = addr[2:1];
    assign tms_host_be_o   = {uds, lds};
    assign tms_host_wdata_o = oEdb;

    reg tms_ack_seen;
    always @(posedge clk) begin
        if (rst || ASn) tms_ack_seen <= 1'b0;
        else if (tms_host_ack_i) tms_ack_seen <= 1'b1;
    end
    wire tms_bus_busy = cs_tms & ~tms_ack_seen;

    reg       snd_wr_q;
    wire      snd_wr_cyc = cs_snd_cmd_w & we & lds & ~ASn;
    always @(posedge clk) snd_wr_q <= rst ? 1'b0 : snd_wr_cyc;
    wire [7:0] snd_status;
    megaphx_sndboard #(.DIV_Z80(6)) u_snd(
        .rst(rst), .clk(clk),
        .cmd_wr_i(snd_wr_cyc & ~snd_wr_q), .cmd_data_i(oEdb[7:0]), .status_o(snd_status),
        .zrom_addr_o(zrom_addr), .zrom_data_i(zrom_data),
        .smp_addr_o(smp_addr), .smp_cs_o(smp_cs), .smp_data_i(smp_data), .smp_ok_i(smp_ok),
        .snd_o(snd_o)
    );
    wire [15:0] snd_stat_rd = {8'h00, snd_status};

    wire [7:0] ppi_rd;
    megaphx_ppi_pic_bridge u_ppi(
        .clk(clk), .rst(rst),
        .addr_sel(addr[2:1]),
        .we(cs_ppi & we), .wdata(oEdb[7:0]),
        .rdata(ppi_rd),
        .start1_i(start1_i), .start2_i(start2_i),
        .dsw1_i(dsw1_i), .dsw2_i(dsw2_i),
        .p1_i(p1_i), .p2_i(p2_i)
    );

    reg [15:0] rdata_q;
    always @(posedge clk) begin
        if (cs_bootrom_hi | cs_bootrom_lo) rdata_q <= main_data;
        else if (cs_data)                  rdata_q <= data_data;
        else if (cs_tms)                    rdata_q <= tms_host_rdata_i;
        else if (cs_snd_stat_r)             rdata_q <= snd_stat_rd;
        else if (cs_ppi)                    rdata_q <= {8'h00, ppi_rd};
        else if (cs_ram)                    rdata_q <= ram_rd;
        else                                 rdata_q <= 16'hffff;
    end
    always @(*) iEdb = rdata_q;

    wire bus_busy = (cs_bootrom_hi & ~main_ok)
                  | (cs_bootrom_lo & ~main_ok)
                  | (cs_data       & ~data_ok)
                  | tms_bus_busy;
    wire bus_cs_dt = cs_bootrom_hi | cs_bootrom_lo | cs_data | cs_tms
                   | cs_ram | cs_ppi | cs_snd_cmd_w | cs_snd_stat_r | cs_unmapped_lo;
    wire dtack_raw;

    megaphx_68kdtack #(.W(8)) u_dtack(
        .rst(rst), .clk(clk),
        .cpu_cen(cpu_cen), .cpu_cenb(cpu_cenb),
        .bus_cs(bus_cs_dt), .bus_busy(bus_busy), .bus_legit(1'b0), .bus_ack(1'b0),
        .ASn(ASn), .DSn({UDSn, LDSn}),
        .num(7'd1), .den(8'd6),
        .wait2(1'b0), .wait3(1'b0),
        .DTACKn(dtack_raw)
    );
    assign DTACKn = (fc == 3'd7) ? 1'b1 : dtack_raw;

endmodule
`default_nettype wire
