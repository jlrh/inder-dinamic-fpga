`default_nettype none

module megaphx_prog_cache #(
  parameter int unsigned IDLE_FLUSH = 32,

  parameter int unsigned AW         = 19
)(
  input  wire        clk,
  input  wire        rst,

  input  wire [AW-1:0] up_addr,
  input  wire [15:0] up_din,
  input  wire        up_we,
  input  wire        up_cs,
  output wire [15:0] up_dout,
  output wire        up_ok,

  output wire [AW-1:0] dn_addr,
  output wire [15:0] dn_din,
  output wire        dn_we,
  output wire        dn_cs,
  input  wire [15:0] dn_dout,
  input  wire        dn_ok
);
  localparam [2:0] C_IDLE = 3'd0, C_LOOK = 3'd1, C_RD = 3'd2, C_OK = 3'd3, C_DROP = 3'd4, C_WAITWB = 3'd5;
  reg  [2:0]  st = C_IDLE;
  reg  [15:0] pdata;

  wire [13:0]    idx      = {up_addr[AW-1], up_addr[12:0]};
  wire [AW-13:0] tag_want = {1'b1, up_addr[AW-2:13]};

  reg         wb_v = 1'b0;
  reg         wb_go = 1'b0;
  reg  [AW-1:0] wb_a;
  reg  [15:0] wb_d;
  reg  [7:0]  idle_cnt = '0;

  wire [15:0] data_q;
  wire [AW-13:0] tag_q;
  reg         fill;
  reg  [15:0] fill_data;

  jtframe_ram #(.DW(16), .AW(14)) u_data(
    .clk(clk), .cen(1'b1), .data(fill_data), .addr(idx), .we(fill), .q(data_q));
  jtframe_ram #(.DW(AW-12), .AW(14)) u_tag(
    .clk(clk), .cen(1'b1), .data(tag_want), .addr(idx), .we(fill), .q(tag_q));

  wire wr_accept = ((st == C_LOOK) || (st == C_IDLE && up_cs)) && up_we && (!wb_v || (!wb_go && wb_a == up_addr));

  wire rd_phase = (st == C_RD);
  assign dn_addr = rd_phase ? up_addr : wb_a;
  assign dn_din  = wb_d;
  assign dn_we   = !rd_phase;
  assign dn_cs   = rd_phase || wb_go;

  wire look_hit = (st == C_LOOK) && !up_we && (tag_q == tag_want);
  wire fast_ok  = look_hit || wr_accept;
  assign up_ok   = (st == C_OK) || fast_ok;
  assign up_dout = look_hit ? data_q : fast_ok ? up_din : pdata;

  always @(*) begin
    fill      = 1'b0;
    fill_data = up_din;
    if (wr_accept) fill = 1'b1;
    if (st == C_RD && dn_ok) begin fill = 1'b1; fill_data = dn_dout; end
  end

  always @(posedge clk) begin

    if (wb_go && dn_ok && !rd_phase) begin
      wb_go <= 1'b0;
      wb_v  <= 1'b0;
    end
    if (st == C_IDLE && !up_cs) idle_cnt <= (idle_cnt == 8'hff) ? idle_cnt : idle_cnt + 1'b1;
    else                        idle_cnt <= '0;
    if (wb_v && !wb_go && !rd_phase && idle_cnt >= IDLE_FLUSH[7:0]) wb_go <= 1'b1;

    if (rst) begin
      st <= C_IDLE;
    end else begin
      case (st)
        C_IDLE: if (up_cs) begin
          if (wr_accept) begin
            wb_v  <= 1'b1;
            wb_a  <= up_addr;
            wb_d  <= up_din;
            st    <= C_DROP;
          end else st <= C_LOOK;
        end
        C_LOOK: begin
          if (up_we) begin
            if (wr_accept) begin
              wb_v  <= 1'b1;
              wb_a  <= up_addr;
              wb_d  <= up_din;
              st    <= C_DROP;
            end else begin
              if (!wb_go) wb_go <= 1'b1;
              st <= C_WAITWB;
            end
          end else if (tag_q == tag_want) begin
            st    <= C_DROP;
          end else if (wb_v && wb_a == up_addr) begin
            pdata <= wb_d;
            st    <= C_OK;
          end else begin
            if (wb_v && !wb_go) wb_go <= 1'b1;
            st <= wb_v ? C_WAITWB : C_RD;
          end
        end
        C_WAITWB: if (!wb_v || (wb_go && dn_ok)) st <= C_LOOK;
        C_RD: if (dn_ok) begin
          pdata <= dn_dout;
          st    <= C_OK;
        end
        C_OK:   st <= C_DROP;
        C_DROP: if (!up_cs) st <= C_IDLE;
        default: st <= C_IDLE;
      endcase
    end
  end
endmodule

`default_nettype wire
