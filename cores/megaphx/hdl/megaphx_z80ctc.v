`default_nettype none

module megaphx_z80ctc(
    input  wire       rst,
    input  wire       clk,
    input  wire       cen,

    input  wire       io_wr_i,
    input  wire [1:0] io_ch_i,
    input  wire [7:0] io_din_i,
    output reg  [7:0] io_dout_o,

    input  wire       m1_n_i,
    input  wire       iorq_n_i,
    input  wire       mreq_n_i,
    input  wire       rd_n_i,
    input  wire [7:0] cpu_din_i,
    output wire       int_n_o,
    output wire       vec_oe_o,
    output wire [7:0] vec_o
);

    reg [3:0] int_en;
    reg [3:0] is_cnt;
    reg [3:0] pre256;
    reg [3:0] trig_ext;
    reg [3:0] wait_tc;
    reg [3:0] wait_trg;
    reg [3:0] running;
    reg [7:0] tconst [0:3];
    reg [7:0] down   [0:3];
    reg [7:0] pre    [0:3];
    reg [3:0] st_int;
    reg [3:0] st_ieo;
    reg [7:0] vec_base;

    integer i;

    reg       wr_q;
    reg [1:0] wr_ch;
    reg [7:0] wr_din;
    wire      wr_pulse = wr_q & ~io_wr_i;

    wire inta_act = ~m1_n_i & ~iorq_n_i;
    reg  inta_q;
    wire inta_end = inta_q & ~inta_act;

    wire [1:0] ack_ch = st_int[0] ? 2'd0 :
                        st_int[1] ? 2'd1 :
                        st_int[2] ? 2'd2 : 2'd3;
    assign vec_o    = {vec_base[7:3], ack_ch, 1'b0};
    assign vec_oe_o = inta_act;

    reg fetch_q, ed_q;
    reg [7:0] fetch_byte;
    wire fetch_act = ~m1_n_i & ~mreq_n_i & ~rd_n_i;
    wire fetch_end = fetch_q & ~fetch_act;
    wire reti_pulse = fetch_end & ed_q & (fetch_byte == 8'h4D);

    always @(posedge clk) begin
        if (rst) begin
            fetch_q <= 1'b0; ed_q <= 1'b0; fetch_byte <= 8'h00; inta_q <= 1'b0; wr_q <= 1'b0;
            wr_ch <= 2'd0; wr_din <= 8'h00;
        end else begin
            fetch_q <= fetch_act;
            inta_q  <= inta_act;
            wr_q    <= io_wr_i;
            if (io_wr_i) begin wr_ch <= io_ch_i; wr_din <= io_din_i; end
            if (fetch_act) fetch_byte <= cpu_din_i;
            if (fetch_end) ed_q <= (fetch_byte == 8'hED);
        end
    end

    reg any_int, blocked;
    always @(*) begin
        any_int = 1'b0;
        blocked = 1'b0;
        for (i = 0; i < 4; i = i + 1) begin
            if (st_ieo[i]) blocked = 1'b1;
            if (!blocked && st_int[i]) any_int = 1'b1;
        end
    end
    assign int_n_o = ~any_int;

    always @(*) io_dout_o = down[io_ch_i];

    wire [3:0] rel_mask = {st_ieo[3] & ~(|st_ieo[2:0]),
                           st_ieo[2] & ~(|st_ieo[1:0]),
                           st_ieo[1] & ~st_ieo[0],
                           st_ieo[0]};
    always @(posedge clk) begin
        if (rst) begin
            int_en <= 4'd0; is_cnt <= 4'd0; pre256 <= 4'd0; trig_ext <= 4'd0;
            wait_tc <= 4'd0; wait_trg <= 4'd0; running <= 4'd0;
            st_int <= 4'd0; st_ieo <= 4'd0; vec_base <= 8'd0;
            for (i = 0; i < 4; i = i + 1) begin
                tconst[i] <= 8'd0; down[i] <= 8'd0; pre[i] <= 8'd0;
            end
        end else begin

            if (cen) begin
                for (i = 0; i < 4; i = i + 1) begin
                    if (running[i] && !is_cnt[i]) begin
                        if (pre[i] == (pre256[i] ? 8'd255 : 8'd15)) begin
                            pre[i] <= 8'd0;
                            if (down[i] == 8'd1) begin
                                down[i] <= tconst[i];
                                if (int_en[i]) st_int[i] <= 1'b1;
                            end else begin
                                down[i] <= down[i] - 8'd1;
                            end
                        end else begin
                            pre[i] <= pre[i] + 8'd1;
                        end
                    end
                end
            end

            if (inta_end) begin
                st_int[ack_ch] <= 1'b0;
                st_ieo[ack_ch] <= 1'b1;
            end

            if (reti_pulse) st_ieo <= st_ieo & ~rel_mask;

            if (wr_pulse) begin
                if (wait_tc[wr_ch]) begin

                    tconst[wr_ch]  <= wr_din;
                    wait_tc[wr_ch] <= 1'b0;
                    if (!is_cnt[wr_ch]) begin
                        if (!trig_ext[wr_ch]) begin
                            running[wr_ch]  <= 1'b1;
                            wait_trg[wr_ch] <= 1'b0;
                            pre[wr_ch]      <= 8'd0;
                            down[wr_ch]     <= wr_din;
                        end else begin
                            wait_trg[wr_ch] <= 1'b1;
                        end
                    end else begin
                        down[wr_ch] <= wr_din;
                    end
                end else if (wr_din[0]) begin

                    int_en[wr_ch]   <= wr_din[7];
                    is_cnt[wr_ch]   <= wr_din[6];
                    pre256[wr_ch]   <= wr_din[5];
                    trig_ext[wr_ch] <= wr_din[3];
                    wait_tc[wr_ch]  <= wr_din[2];
                    if (wr_din[1]) begin
                        running[wr_ch]  <= 1'b0;
                        wait_trg[wr_ch] <= 1'b0;
                    end

                end else if (wr_ch == 2'd0) begin

                    vec_base <= {wr_din[7:3], 3'b000};
                end
            end
        end
    end
endmodule
