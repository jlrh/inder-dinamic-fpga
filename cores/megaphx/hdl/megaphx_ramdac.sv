`default_nettype none

module megaphx_ramdac (
  input  logic        clk,
  input  logic        rst,

  input  logic        sel_index_w_i,
  input  logic        sel_index_r_w_i,
  input  logic        sel_pal_w_i,
  input  logic        sel_pal_r_i,
  input  logic [7:0]  wdata_i,
  output logic [7:0]  rdata_o,

  input  logic [7:0]  video_addr_i,
  output logic [23:0] video_rgb_o
);

  logic [7:0] pal_index_w_q, pal_index_r_q;
  logic [1:0] sub_w_q, sub_r_q;

  (* ramstyle = "no_rw_check" *) logic [7:0] ram_r [0:255];
  (* ramstyle = "no_rw_check" *) logic [7:0] ram_g [0:255];
  (* ramstyle = "no_rw_check" *) logic [7:0] ram_b [0:255];

  always_ff @(posedge clk) begin
    if (rst) begin
      pal_index_w_q <= '0;
      pal_index_r_q <= '0;
      sub_w_q       <= '0;
      sub_r_q       <= '0;
    end else begin
      if (sel_index_w_i) begin
        pal_index_w_q <= wdata_i;
        sub_w_q       <= '0;
      end
      if (sel_index_r_w_i) begin
        pal_index_r_q <= wdata_i;
        sub_r_q       <= '0;
      end
      if (sel_pal_w_i) begin
        unique case (sub_w_q)
          2'd0: ram_r[pal_index_w_q] <= wdata_i;
          2'd1: ram_g[pal_index_w_q] <= wdata_i;
          default: ram_b[pal_index_w_q] <= wdata_i;
        endcase
        if (sub_w_q == 2'd2) begin
          sub_w_q       <= '0;
          pal_index_w_q <= pal_index_w_q + 1'b1;
        end else begin
          sub_w_q <= sub_w_q + 1'b1;
        end
      end
      if (sel_pal_r_i) begin
        if (sub_r_q == 2'd2) begin
          sub_r_q       <= '0;
          pal_index_r_q <= pal_index_r_q + 1'b1;
        end else begin
          sub_r_q <= sub_r_q + 1'b1;
        end
      end
    end
  end

  (* ramstyle = "no_rw_check" *) logic [7:0] cpu_q_r, cpu_q_g, cpu_q_b;
  always_ff @(posedge clk) begin
    cpu_q_r <= ram_r[pal_index_r_q];
    cpu_q_g <= ram_g[pal_index_r_q];
    cpu_q_b <= ram_b[pal_index_r_q];
  end
  always_comb begin
    unique case (sub_r_q)
      2'd0: rdata_o = cpu_q_r;
      2'd1: rdata_o = cpu_q_g;
      default: rdata_o = cpu_q_b;
    endcase
  end

  logic [7:0] vid_q_r, vid_q_g, vid_q_b;
  always_ff @(posedge clk) begin
    vid_q_r <= ram_r[video_addr_i];
    vid_q_g <= ram_g[video_addr_i];
    vid_q_b <= ram_b[video_addr_i];
  end
`ifdef SIM_PALFORCE

  logic [7:0] vid_idx_q;
  always_ff @(posedge clk) vid_idx_q <= video_addr_i;
  assign video_rgb_o = (vid_idx_q == 8'd0) ? 24'h000000 :
                       {vid_idx_q[0] ? 8'hff : 8'h40, vid_idx_q[1] ? 8'hff : 8'h40, vid_idx_q[2] ? 8'hff : 8'h40};
`else
  assign video_rgb_o = {vid_q_r, vid_q_g, vid_q_b};
`endif

endmodule : megaphx_ramdac

`default_nettype wire
