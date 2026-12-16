`default_nettype none

module megaphx_inputs(
    input  wire [6:0] joystick1_i,
    input  wire [6:0] joystick2_i,
    input  wire [1:0] coin_i,
    input  wire [1:0] cab_1p_i,
    output wire [7:0] p1_o,
    output wire [7:0] p2_o,
    output wire       start1_o,
    output wire       start2_o
);
    function automatic [7:0] port(input [6:0] j, input coin_n);
        port = { j[4],
                 j[0],
                 j[1],
                 j[2],
                 j[3],
                 j[6],
                 coin_n,
                 j[5] };
    endfunction

    assign p1_o     = port(joystick1_i, coin_i[0]);
    assign p2_o     = port(joystick2_i, coin_i[1]);
    assign start1_o = ~cab_1p_i[0];
    assign start2_o = ~cab_1p_i[1];
endmodule

`default_nettype wire
