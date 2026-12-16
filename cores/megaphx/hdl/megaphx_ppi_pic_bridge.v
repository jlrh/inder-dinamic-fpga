`default_nettype none

module megaphx_ppi_pic_bridge(
    input   wire        clk,
    input   wire        rst,

    input   wire  [1:0] addr_sel,
    input   wire         we,
    input   wire  [7:0]  wdata,
    output  reg   [7:0]  rdata,

    input   wire         start1_i,
    input   wire         start2_i,
    input   wire  [7:0]  dsw1_i,
    input   wire  [7:0]  dsw2_i,

    input   wire  [7:0]  p1_i,
    input   wire  [7:0]  p2_i
);

    wire cen_pic = 1'b1;

    reg [7:0] ctrl_q;
    always @(posedge clk) begin
        if (rst) begin
            ctrl_q <= 8'h00;
        end else if (we && addr_sel == 2'd3 && wdata[7]) begin
            ctrl_q <= wdata;
        end
    end

    wire portc_direct_we = we & (addr_sel == 2'd2);
    wire portc_bsr_we    = we & (addr_sel == 2'd3) & ~wdata[7];

    reg [7:0] portc_q;
    wire [7:0] portc_q_next =
        portc_direct_we ? wdata :
        portc_bsr_we    ? ((portc_q & ~(8'h01 << wdata[3:1])) | ({7'h00, wdata[0]} << wdata[3:1])) :
        portc_q;

    always @(posedge clk) begin
        if (rst) portc_q <= 8'h00;
        else     portc_q <= portc_q_next;
    end

    wire ppi_to_pic_data  = portc_q[6];
    wire ppi_to_pic_clock = portc_q[7];

    wire        pic_porta_rd_pulse;
    reg         ppi_to_pic_command_q;
    always @(posedge clk) begin
        if (rst) ppi_to_pic_command_q <= 1'b0;
        else if ((portc_direct_we | portc_bsr_we) & portc_q_next[4])
            ppi_to_pic_command_q <= 1'b1;
        else if (cen_pic & pic_porta_rd_pulse)
            ppi_to_pic_command_q <= 1'b0;
    end

    always @(*) begin
        case (addr_sel)
            2'd0: rdata = p1_i;
            2'd1: rdata = p2_i;
            2'd2: rdata = {4'h0, pic_to_ppi_clock, 1'b0, pic_to_ppi_data, 1'b0};
            default: rdata = ctrl_q;
        endcase
    end

    wire dsw_shift_load = pic_portb_o[2] & pic_portb_oe[2];
    wire dsw_clock      = pic_portb_o[3] & pic_portb_oe[3];
    wire dsw_qh;

    megaphx_dsw_shifter u_dsw(
        .clk(clk), .rst(rst),
        .dsw1_i(dsw1_i), .dsw2_i(dsw2_i),
        .shift_load_i(dsw_shift_load), .clk_in_i(dsw_clock),
        .qh_o(dsw_qh)
    );

    wire [3:0] pic_porta_i = {ppi_to_pic_clock, 1'b0, 1'b0, ppi_to_pic_data};
    wire [3:0] pic_porta_o, pic_porta_oe;
    wire [7:0] pic_portb_i = {2'b00, ~start2_i, ~start1_i, 2'b00, dsw_qh, ppi_to_pic_command_q};
    wire [7:0] pic_portb_o, pic_portb_oe;

    megaphx_pic16c54 u_pic(
        .clk(clk), .cen(cen_pic), .rst(rst),
        .porta_i(pic_porta_i), .porta_o(pic_porta_o), .porta_oe(pic_porta_oe),
        .portb_i(pic_portb_i), .portb_o(pic_portb_o), .portb_oe(pic_portb_oe),
        .porta_rd_pulse_o(pic_porta_rd_pulse),
        .dbg_pc_o(), .dbg_illegal_o()
    );

    wire pic_to_ppi_data  = pic_porta_o[0] & pic_porta_oe[0];
    wire pic_to_ppi_clock = pic_porta_o[2] & pic_porta_oe[2];

endmodule
`default_nettype wire
