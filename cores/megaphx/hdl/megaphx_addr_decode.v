`default_nettype none

module megaphx_addr_decode(
    input   wire        rst,
    input   wire        clk,
    input   wire        cpu_cen,
    input   wire [23:1] addr,
    input   wire        lds,

    output  wire        boot_active_o,
    output  wire        cs_bootrom_hi_o,
    output  wire        cs_bootrom_lo_o,
    output  wire        cs_data_o,
    output  wire        cs_tms_o,
    output  wire        cs_snd_cmd_w_o,
    output  wire        cs_snd_stat_r_o,
    output  wire        cs_ppi_o,
    output  wire        cs_ram_o,
    output  wire        cs_unmapped_lo_o
);

    reg [5:0] boot_cnt;
    reg       boot_active;
    always @(posedge clk) begin
        if (rst) begin
            boot_cnt    <= 6'd0;
            boot_active <= 1'b1;
        end else if (cpu_cen && boot_active) begin
            if (boot_cnt == 6'd49) boot_active <= 1'b0;
            else                   boot_cnt    <= boot_cnt + 6'd1;
        end
    end
    assign boot_active_o = boot_active;

    assign cs_bootrom_hi_o  = (addr[23:18] == 6'b111111);
    assign cs_data_o        = (addr[23:20] == 4'h8);
    assign cs_tms_o         = (addr[23:3]  == 21'h08000);
    assign cs_snd_cmd_w_o   = (addr[23:1]  == 23'h028000);
    assign cs_snd_stat_r_o  = (addr[23:1]  == 23'h028001);
    assign cs_ppi_o         = (addr[23:3]  == 21'h0c000) & lds;

    assign cs_bootrom_lo_o  = boot_active  & (addr[23:18] == 6'b000000);
    assign cs_ram_o         = ~boot_active & (addr[23:16] == 8'h00);
    assign cs_unmapped_lo_o = ~boot_active & (addr[23:18] == 6'b000000) & (addr[17:16] != 2'b00);

endmodule
`default_nettype wire
