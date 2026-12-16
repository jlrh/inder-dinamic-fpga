`default_nettype none

module megaphx_vidsync #(
    parameter [23:0] WATCHDOG = 24'd2_000_000
)(
    input  wire        clk,
    input  wire [23:0] game_rgb_i,
    input  wire        game_hs_i, game_vs_i, game_lhbl_i, game_lvbl_i, game_pxl_cen_i, game_pxl2_cen_i,
    output wire [23:0] rgb_o,
    output wire        hs_o, vs_o, lhbl_o, lvbl_o, pxl_cen_o, pxl2_cen_o
);

    reg [23:0] wd = 24'd0;
    reg        ghs_q = 1'b0;
    always @(posedge clk) begin
        ghs_q <= game_hs_i;
        if (game_hs_i && !ghs_q)  wd <= 24'd0;
        else if (wd != WATCHDOG)  wd <= wd + 24'd1;
    end
    wire fallback_on = (wd == WATCHDOG);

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
    always @(posedge clk) if (pxl_t) begin
        if (h == 9'd401) begin
            h <= 9'd0;
            if (v == 9'd312) v <= 9'd0; else v <= v + 9'd1;
        end else h <= h + 9'd1;
    end

    reg d_hs = 1'b0, d_vs = 1'b0, d_lhbl = 1'b0, d_lvbl = 1'b0, d_pxl = 1'b0, d_pxl2 = 1'b0;
    always @(posedge clk) begin
        if (pxl_t) begin
            d_hs   <= (h < 9'd16);
            d_vs   <= (v < 9'd10);
            d_lhbl <= (h >= 9'd28)  && (h < 9'd352);
            d_lvbl <= (v >= 9'd66)  && (v < 9'd266);
        end
        d_pxl  <= pxl_t;
        d_pxl2 <= pxl2_t;
    end

    assign rgb_o      = game_rgb_i;
    assign hs_o       = fallback_on ? d_hs   : game_hs_i;
    assign vs_o       = fallback_on ? d_vs   : game_vs_i;
    assign lhbl_o     = fallback_on ? d_lhbl : game_lhbl_i;
    assign lvbl_o     = fallback_on ? d_lvbl : game_lvbl_i;
    assign pxl_cen_o  = fallback_on ? d_pxl  : game_pxl_cen_i;
    assign pxl2_cen_o = fallback_on ? d_pxl2 : game_pxl2_cen_i;
endmodule

`default_nettype wire
