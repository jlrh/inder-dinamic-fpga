`default_nettype none

module megaphx_perfmon(
    input  wire        clk,
    input  wire        rst,
    input  wire        lvbl,
    input  wire        tms_req,
    input  wire        tms_ack,
    input  wire        vram_cs,
    input  wire        vram_ok,
    input  wire        scan_cs,
    input  wire        scan_ok,
    input  wire        host_req,
    input  wire        host_ack,
    input  wire        scr_pulse,
    input  wire [13:0] scr_addr,
    input  wire [3:0]  sel,
    input  wire        peak,
    input  wire        clr,
    output reg  [7:0]  view
);
    localparam N = 7;
    reg [19:0] cnt [0:N-1];
    reg [7:0]  last [0:N-1];
    reg [7:0]  pk   [0:N-1];
    wire [N-1:0] ev = { host_req & ~host_ack, scan_cs & ~scan_ok, vram_cs, vram_cs & ~vram_ok,
                        tms_req & ~tms_ack, tms_req, 1'b1 };

    reg        lvbl_q = 1'b1;
    wire       frame_end = lvbl_q & ~lvbl;

    reg        first_q = 1'b1;
    reg [13:0] page_q = 14'd0, page_prev = 14'd0;
    reg [63:0] flip_hist = 64'd0;
    reg [6:0]  flips = 7'd0, flips_min = 7'd127;
    reg [7:0]  since = 8'd0, since_max = 8'd0;

    function [7:0] sat8(input [19:0] v);
        sat8 = v[19:12];
    endfunction

    integer i;
    always @(posedge clk) begin
        lvbl_q <= lvbl;
        if (scr_pulse && first_q) begin page_q <= scr_addr; first_q <= 1'b0; end
        for (i = 0; i < N; i = i + 1)
            if (ev[i] && cnt[i] != 20'hfffff) cnt[i] <= cnt[i] + 20'd1;
        if (frame_end) begin
            first_q    <= 1'b1;
            page_prev  <= page_q;
            flip_hist  <= {flip_hist[62:0], page_q != page_prev};
            flips      <= flips + {6'd0, page_q != page_prev} - {6'd0, flip_hist[63]};
            since      <= (page_q != page_prev) ? 8'd0 : (since == 8'hff ? since : since + 8'd1);
            for (i = 0; i < N; i = i + 1) begin
                last[i] <= sat8(cnt[i]);
                if (sat8(cnt[i]) > pk[i]) pk[i] <= sat8(cnt[i]);
                cnt[i]  <= {19'd0, ev[i]};
            end
            if (since > since_max) since_max <= since;
            if (flips < flips_min) flips_min <= flips;
        end
        if (rst || clr) begin
            for (i = 0; i < N; i = i + 1) pk[i] <= 8'd0;
            since_max <= 8'd0;
            flips_min <= 7'd127;
        end
    end

    always @(posedge clk) begin
        case (sel)
            4'd7:    view <= peak ? {1'b0, flips_min} : {1'b0, flips};
            4'd8:    view <= peak ? since_max : since;
            default: view <= (sel < N) ? (peak ? pk[sel[2:0]] : last[sel[2:0]]) : 8'h00;
        endcase
    end
endmodule

`default_nettype wire
