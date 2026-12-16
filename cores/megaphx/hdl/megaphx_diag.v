`default_nettype none

module megaphx_diag #(
    parameter [23:0] WATCHDOG = 24'd2_000_000
)(
    input  wire        clk,

    input  wire [23:0] game_rgb_i,
    input  wire        game_hs_i, game_vs_i, game_lhbl_i, game_lvbl_i, game_pxl_cen_i, game_pxl2_cen_i,

    input  wire [25:0] flags_i,
    input  wire [22:0] addr68_i,
    input  wire [31:0] pc34_i,
    input  wire [15:0] count_i,
    input  wire [15:0] x1_i, x2_i, x3_i,

    output wire [23:0] rgb_o,
    output wire        hs_o, vs_o, lhbl_o, lvbl_o, pxl_cen_o, pxl2_cen_o,
    output wire        diag_on_o
);

    reg [23:0] wd = 24'd0;
    reg        ghs_q = 1'b0;
    always @(posedge clk) begin
        ghs_q <= game_hs_i;
        if (game_hs_i && !ghs_q)   wd <= 24'd0;
        else if (wd != WATCHDOG)   wd <= wd + 24'd1;
    end
    wire diag_on = (wd == WATCHDOG);
    assign diag_on_o = diag_on;

    localparam [31:0] STEP  = 32'd596_523_236;
    localparam [31:0] STEP2 = 32'd1_193_046_472;
    reg [31:0] acc1 = 32'd0, acc2 = 32'd0;
    wire [32:0] sum1 = {1'b0, acc1} + {1'b0, STEP};
    wire [32:0] sum2 = {1'b0, acc2} + {1'b0, STEP2};
    always @(posedge clk) begin
        acc1 <= sum1[31:0];
        acc2 <= sum2[31:0];
    end
    wire pxl_t  = sum1[32];
    wire pxl2_t = sum2[32];

    reg [8:0] h = 9'd0, v = 9'd0;
    reg [3:0] cx = 4'd0, cy = 4'd0;
    reg [4:0] col = 5'd0, row = 5'd0;
    always @(posedge clk) if (pxl_t) begin
        if (h == 9'd401) begin
            h <= 9'd0; cx <= 4'd0; col <= 5'd0;
            if (v == 9'd312) begin v <= 9'd0; cy <= 4'd0; row <= 5'd0; end
            else begin
                v <= v + 9'd1;
                if (cy == 4'd11) begin cy <= 4'd0; row <= row + 5'd1; end else cy <= cy + 4'd1;
            end
        end else begin
            h <= h + 9'd1;
            if (cx == 4'd11) begin cx <= 4'd0; col <= col + 5'd1; end else cx <= cx + 4'd1;
        end
    end

    reg [25:0] flags_l = 26'd0; reg [22:0] addr_l = 23'd0; reg [31:0] pc_l = 32'd0; reg [15:0] cnt_l = 16'd0, x1_l = 16'd0, x2_l = 16'd0, x3_l = 16'd0;
    always @(posedge clk) if (pxl_t && h == 9'd0 && v == 9'd0) begin
        flags_l <= flags_i; addr_l <= addr68_i; pc_l <= pc34_i; cnt_l <= count_i; x1_l <= x1_i; x2_l <= x2_i; x3_l <= x3_i;
    end

    reg bitv, insel;
    always @* begin
        bitv  = 1'b0;
        insel = 1'b0;
        case (row)
            5'd1: if (col < 5'd26) begin insel = 1'b1; bitv = flags_l[col]; end
            5'd3: if (col < 5'd23) begin insel = 1'b1; bitv = addr_l[5'd22 - col]; end
            5'd5: if (col < 5'd16) begin insel = 1'b1; bitv = pc_l[5'd31 - col]; end
            5'd7: if (col < 5'd16) begin insel = 1'b1; bitv = pc_l[4'd15 - col[3:0]]; end
            5'd9: if (col < 5'd16) begin insel = 1'b1; bitv = cnt_l[4'd15 - col[3:0]]; end
            5'd11: if (col < 5'd16) begin insel = 1'b1; bitv = x1_l[4'd15 - col[3:0]]; end
            5'd13: if (col < 5'd16) begin insel = 1'b1; bitv = x2_l[4'd15 - col[3:0]]; end
            5'd15: if (col < 5'd16) begin insel = 1'b1; bitv = x3_l[4'd15 - col[3:0]]; end
            default: ;
        endcase
    end
    wire inner = (cx >= 4'd1) && (cx <= 4'd10) && (cy >= 4'd1) && (cy <= 4'd10);
    wire [23:0] cell_rgb = !(insel && inner) ? 24'h000000 : (bitv ? 24'h00C800 : 24'h500000);

    reg [23:0] d_rgb = 24'd0;
    reg        d_hs = 1'b0, d_vs = 1'b0, d_lhbl = 1'b0, d_lvbl = 1'b0, d_pxl = 1'b0, d_pxl2 = 1'b0;
    always @(posedge clk) begin
        if (pxl_t) begin
            d_rgb  <= cell_rgb;

            d_hs   <= (h < 9'd16);
            d_vs   <= (v < 9'd10);
            d_lhbl <= (h >= 9'd28) && (h < 9'd352);
            d_lvbl <= (v >= 9'd66) && (v < 9'd266);
        end
        d_pxl  <= pxl_t;
        d_pxl2 <= pxl2_t;
    end

    assign rgb_o      = diag_on ? d_rgb  : game_rgb_i;
    assign hs_o       = diag_on ? d_hs   : game_hs_i;
    assign vs_o       = diag_on ? d_vs   : game_vs_i;
    assign lhbl_o     = diag_on ? d_lhbl : game_lhbl_i;
    assign lvbl_o     = diag_on ? d_lvbl : game_lvbl_i;
    assign pxl_cen_o  = diag_on ? d_pxl  : game_pxl_cen_i;
    assign pxl2_cen_o = diag_on ? d_pxl2 : game_pxl2_cen_i;
endmodule

`default_nettype wire
