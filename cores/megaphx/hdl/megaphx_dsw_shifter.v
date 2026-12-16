`default_nettype none

module megaphx_dsw_shifter(
    input   wire        clk,
    input   wire        rst,

    input   wire [7:0]  dsw1_i,
    input   wire [7:0]  dsw2_i,

    input   wire         shift_load_i,

    input   wire         clk_in_i,

    output  wire         qh_o

);

    reg [7:0] sh0_q, sh1_q;
    reg       clk_in_q;

    wire clk_in_rising = clk_in_i & ~clk_in_q;

    always @(posedge clk) begin
        if (rst) begin
            clk_in_q <= 1'b0;
            sh0_q    <= 8'h00;
            sh1_q    <= 8'h00;
        end else begin
            clk_in_q <= clk_in_i;
            if (clk_in_rising) begin
                if (shift_load_i) begin
                    sh0_q <= {sh0_q[6:0], 1'b0};
                    sh1_q <= {sh1_q[6:0], sh0_q[7]};
                end else begin
                    sh0_q <= dsw1_i;
                    sh1_q <= dsw2_i;
                end
            end
        end
    end

    assign qh_o = sh1_q[7];

endmodule
`default_nettype wire
