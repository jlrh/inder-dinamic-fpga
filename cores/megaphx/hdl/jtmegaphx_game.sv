`default_nettype none

module jtmegaphx_game(
    `include "jtframe_game_ports.inc"
);
    import tms34010_pkg::*;

    wire vclk_i, vclk_rst_i, vclk2x_i, vclk2x_rst_i;
    megaphx_vclk_gen #(.FREE_RUN(1)) u_vclk_gen(
    .crt15k_i(status[13]),
        .clk(clk), .rst(rst),
        .vclk_i(vclk_i), .vclk_rst_i(vclk_rst_i),
        .vclk2x_i(vclk2x_i), .vclk2x_rst_i(vclk2x_rst_i)
    );

    wire         tms_hcs_n, tms_host_req, tms_host_we;
    host_reg_sel_t tms_host_reg;
    wire  [1:0]  tms_host_be;
    wire  [15:0] tms_host_wdata;
    wire  [15:0] tms_host_rdata;
    wire         tms_host_ack, tms_host_busy;
    wire         tms_hint_n;

    wire [7:0] p1, p2;
    wire       start1, start2;
    megaphx_inputs u_inputs(
        .joystick1_i(joystick1[6:0]), .joystick2_i(joystick2[6:0]),
        .coin_i(coin[1:0]), .cab_1p_i(cab_1p[1:0]),
        .p1_o(p1), .p2_o(p2), .start1_o(start1), .start2_o(start2)
    );

    megaphx_main u_main(
        .rst(rst), .clk(clk),
        .main_addr(main_addr), .main_cs(main_cs), .main_data(main_data), .main_ok(main_ok),
        .data_addr(data_addr), .data_cs(data_cs), .data_data(data_data), .data_ok(data_ok),
        .tms_hcs_n_o(tms_hcs_n), .tms_host_req_o(tms_host_req), .tms_host_we_o(tms_host_we),
        .tms_host_reg_o(tms_host_reg), .tms_host_be_o(tms_host_be), .tms_host_wdata_o(tms_host_wdata),
        .tms_host_rdata_i(tms_host_rdata), .tms_host_ack_i(tms_host_ack), .tms_host_busy_i(tms_host_busy),
        .tms_hint_n_i(tms_hint_n),
        .start1_i(start1), .start2_i(start2),
        .dsw1_i(dipsw[7:0]), .dsw2_i(dipsw[15:8]),

        .p1_i(p1), .p2_i(p2),

        .zrom_addr(zrom_addr), .zrom_data(zrom_data),
        .smp_addr(smp_addr), .smp_cs(smp_cs), .smp_data(smp_data), .smp_ok(smp_ok),
        .snd_o(snd_mono),
        .cpu_addr_dbg(cpu_addr_dbg)
    );

    wire signed [15:0] snd_mono;
    wire [23:1]        cpu_addr_dbg;
    reg  [10:0] sample_cnt;
    always @(posedge clk) sample_cnt <= (rst || sample_cnt == 11'd999) ? 11'd0 : sample_cnt + 11'd1;
    assign sample = (sample_cnt == 11'd0);
`ifndef JTFRAME_STEREO
    assign snd = snd_mono;
`else
    assign snd_left  = snd_mono;
    assign snd_right = snd_mono;
`endif

    wire                   cycle_req;
    local_cycle_kind_t     cycle_kind;
    wire [ADDR_WIDTH-1:0]  cycle_addr;
    local_word_t           cycle_wdata;
    wire [13:0]            cycle_srfaddr;
    wire [15:0]            cycle_dpytap;
    wire                   cycle_screen_org;
    wire [7:0]             cycle_dram_row;
    local_word_t           cycle_rdata;
    local_word_t           cycle_io_rdata;
    wire                   cycle_ack;

    wire vt_hsync, vt_vsync, vt_hblank, vt_vblank, vt_blank, vt_hsync_oe, vt_vsync_oe;
    wire [ADDR_WIDTH-1:0] tms_pc;
    wire [15:0] dbg_vcount;
    wire        dbg_die;
    wire        dbg_evict;
    wire        dbg_phys;
    wire        dbg_dpyint;
    wire        dbg_iowr;
    wire [4:0]  dbg_iowr_idx;
    wire [15:0] dbg_iowr_data;
    wire        dbg_iowr2;
    wire [4:0]  dbg_iowr2_idx;
    wire [15:0] dbg_iowr2_data;
    wire        dbg_iowr_host;
    wire                  tms_illegal;

    wire        scr_pulse, scr_org;
    wire [13:0] scr_srfaddr;
    wire [15:0] scr_dpytap;

    tms34010_system #(.DIRECT_SCREEN(1'b1), .DRAM_REFRESH(1'b0)) u_tms(
        .clk(clk), .vclk_i(vclk_i), .rst(rst), .vclk_rst_i(vclk_rst_i),

        .video_hsync_n_i(1'b1), .video_vsync_n_i(1'b1),
        .run_emu_n_i(1'b1), .emua_n_o(),
        .hcs_n_i(tms_hcs_n), .host_req_i(tms_host_req), .host_we_i(tms_host_we),
        .host_reg_i(tms_host_reg), .host_be_i(tms_host_be), .host_wdata_i(tms_host_wdata),
        .host_rdata_o(tms_host_rdata), .host_ack_o(tms_host_ack), .host_busy_o(tms_host_busy),
        .hint_n_o(tms_hint_n),

        .lint1_n_i(1'b1), .lint2_n_i(1'b1), .dpyint_set_i(1'b0),
        .hold_req_i(1'b0), .hold_ack_o(),
        .video_hsync_o(vt_hsync), .video_vsync_o(vt_vsync),
        .video_hblank_o(vt_hblank), .video_vblank_o(vt_vblank), .video_blank_o(vt_blank),
        .video_hsync_oe_o(vt_hsync_oe), .video_vsync_oe_o(vt_vsync_oe),
        .cycle_req_o(cycle_req), .cycle_kind_o(cycle_kind), .cycle_addr_o(cycle_addr),
        .cycle_wdata_o(cycle_wdata), .cycle_io_rdata_o(cycle_io_rdata), .cycle_iaq_o(),
        .cycle_srfaddr_o(cycle_srfaddr), .cycle_dpytap_o(cycle_dpytap),
        .cycle_screen_org_o(cycle_screen_org), .cycle_dram_row_o(cycle_dram_row),
        .cycle_rdata_i(cycle_rdata), .cycle_ack_i(cycle_ack),
        .state_o(), .pc_o(tms_pc), .instr_word_o(), .illegal_opcode_o(tms_illegal),
        .dbg_vcount_o(dbg_vcount), .dbg_die_o(dbg_die), .dbg_dpyint_pulse_o(dbg_dpyint),
        .dbg_iowr_o(dbg_iowr), .dbg_iowr_idx_o(dbg_iowr_idx), .dbg_iowr_data_o(dbg_iowr_data),
        .dbg_iowr2_o(dbg_iowr2), .dbg_iowr2_idx_o(dbg_iowr2_idx), .dbg_iowr2_data_o(dbg_iowr2_data),
        .dbg_iowr_host_o(dbg_iowr_host),
        .screen_direct_pulse_o(scr_pulse), .screen_direct_srfaddr_o(scr_srfaddr),
        .screen_direct_dpytap_o(scr_dpytap), .screen_direct_org_o(scr_org)
    );

    wire [23:0] pxrgb;
    wire        vt_out_hsync, vt_out_vsync, vt_out_hblank, vt_out_vblank;

    reg bpp4 = 1'b0, edge_hdr = 1'b0;
    always @(posedge clk) if (header && prog_we && prog_addr[3:0] == 4'd0) begin
        bpp4     <= prog_data[0];
        edge_hdr <= prog_data[1];
    end

    megaphx_video_top #(.DIRECT_SCREEN(1'b1), .VROW(1'b1), .PROG_CACHE(1'b1), .LINE_ALIGN(1'b1)) u_video(
        .clk(clk), .rst(rst), .bpp8_i(~bpp4), .edge_mask_i(edge_hdr & ~status[11]),
        .cycle_req_i(cycle_req), .cycle_kind_i(cycle_kind), .cycle_addr_i(cycle_addr),
        .cycle_wdata_i(cycle_wdata), .cycle_io_rdata_i(cycle_io_rdata), .cycle_srfaddr_i(cycle_srfaddr),
        .cycle_dpytap_i(cycle_dpytap), .cycle_screen_org_i(cycle_screen_org),
        .cycle_rdata_o(cycle_rdata), .cycle_ack_o(cycle_ack),
        .vram_addr_o(vram_addr), .vram_din_o(vram_din), .vram_we_o(vram_we),
        .vram_cs_o(vram_cs), .vram_dout_i(vram_data), .vram_ok_i(vram_ok),
        .vram_scan_addr_o(vram_scan_addr), .vram_scan_cs_o(vram_scan_cs),
        .vram_scan_dout_i(vram_scan_data), .vram_scan_ok_i(vram_scan_ok),
        .vclk_i(vclk_i), .vclk_rst_i(vclk_rst_i),
        .screen_direct_pulse_i(scr_pulse), .screen_direct_srfaddr_i(scr_srfaddr),
        .screen_direct_dpytap_i(scr_dpytap), .screen_direct_org_i(scr_org),
        .vclk2x_i(vclk2x_i), .vclk2x_rst_i(vclk2x_rst_i), .crt15k_i(status[13]),
        .hsync_i(vt_hsync), .vsync_i(vt_vsync), .hblank_i(vt_hblank), .vblank_i(vt_vblank),
        .hsync_o(vt_out_hsync), .vsync_o(vt_out_vsync),
        .hblank_o(vt_out_hblank), .vblank_o(vt_out_vblank),
        .pixel_rgb_o(pxrgb),
        .dbg_evict_o(dbg_evict), .dbg_phys_o(dbg_phys)
    );

    wire [23:0] game_rgb;
    wire        g_hs, g_vs, g_lhbl, g_lvbl, g_pxl, g_pxl2;
    megaphx_video_cdc_bridge u_cdc_bridge(
        .vclk_i(vclk2x_i), .vclk_rst_i(vclk2x_rst_i),
        .hsync_i(vt_out_hsync), .vsync_i(vt_out_vsync),
        .hblank_i(vt_out_hblank), .vblank_i(vt_out_vblank),
        .pixel_rgb_i(pxrgb),
        .clk(clk),
        .rgb_o(game_rgb), .HS(g_hs), .VS(g_vs), .LHBL(g_lhbl), .LVBL(g_lvbl),
        .pxl_cen(g_pxl), .pxl2_cen(g_pxl2)
    );

    reg  [24:0] d_hb   = 25'd0;
    reg  [25:0] d_flags = 26'd0;
    reg  [15:0] d_hostwr = 16'd0;
    reg  [6:0]  d_zr = 7'd0;
    reg  [12:0] d_zrom_q = 13'd0;
    reg         d_hs_q = 1'b0, d_hint_q = 1'b1, d_wr_q = 1'b0;

    reg  [15:0] d_ms_div = 16'd0, d_rst_ms = 16'd0, d_rst_cnt = 16'd0, d_run_ms = 16'd0;
    reg         d_rst_q = 1'b1;
    wire        d_ms_tick = (d_ms_div == 16'd47999);
    always @(posedge clk) begin
        d_hb     <= d_hb + 25'd1;
        d_hs_q   <= vt_hsync;
        d_hint_q <= tms_hint_n;
        d_zrom_q <= zrom_addr;
        d_wr_q   <= tms_host_req & tms_host_we;
        d_flags[0] <= d_hb[24];
        d_flags[1] <= ~rst;
        d_rst_q    <= rst;
        d_ms_div   <= d_ms_tick ? 16'd0 : d_ms_div + 16'd1;
        if (rst && !d_rst_q)  d_rst_cnt <= d_rst_cnt + 16'd1;
        if (rst) begin
            d_run_ms <= 16'd0;
            if (d_ms_tick && d_rst_ms != 16'hFFFF) d_rst_ms <= d_rst_ms + 16'd1;
        end else begin
            d_rst_ms <= 16'd0;
            if (d_ms_tick && d_run_ms != 16'hFFFF) d_run_ms <= d_run_ms + 16'd1;
        end
        if (!rst && d_rst_q) begin
            d_flags[25:2] <= 24'd0; d_hostwr <= 16'd0; d_zr <= 7'd0;
        end else if (!rst) begin
            if (main_cs & main_ok)                 d_flags[2]  <= 1'b1;
            if (data_cs & data_ok)                 d_flags[3]  <= 1'b1;
            if (tms_host_req)                      d_flags[4]  <= 1'b1;
            if (tms_host_req & tms_host_we & ~d_wr_q) d_hostwr <= d_hostwr + 16'd1;
            if (d_hostwr >= 16'd800)               d_flags[5]  <= 1'b1;
            if (tms_pc[31:16] == 16'hFFC0)         d_flags[6]  <= 1'b1;
            if (tms_illegal)                       d_flags[7]  <= 1'b1;
            if (vt_hsync ^ d_hs_q)                 d_flags[8]  <= 1'b1;
            if (vram_we & vram_cs)                 d_flags[9]  <= 1'b1;
            if (vram_ok)                           d_flags[10] <= 1'b1;
            if (zrom_addr != d_zrom_q && d_zr != 7'h7f) d_zr <= d_zr + 7'd1;
            if (d_zr == 7'h7f)                     d_flags[11] <= 1'b1;
            if (smp_cs & smp_ok)                   d_flags[12] <= 1'b1;
            if (~tms_hint_n & d_hint_q)            d_flags[13] <= 1'b1;
            if (cpu_addr_dbg[23])                  d_flags[14] <= 1'b1;
            if (cpu_addr_dbg[23:18] == 6'b111111)  d_flags[15] <= 1'b1;
            if (snd_mono != 16'sd0)                d_flags[16] <= 1'b1;
        end
    end

    wire [23:0] vidsync_rgb;
    megaphx_vidsync u_vidsync(
        .clk(clk), .game_rgb_i(game_rgb),
        .game_hs_i(g_hs), .game_vs_i(g_vs), .game_lhbl_i(g_lhbl), .game_lvbl_i(g_lvbl),
        .game_pxl_cen_i(g_pxl), .game_pxl2_cen_i(g_pxl2),
        .rgb_o(vidsync_rgb), .hs_o(HS), .vs_o(VS), .lhbl_o(LHBL), .lvbl_o(LVBL),
        .pxl_cen_o(pxl_cen), .pxl2_cen_o(pxl2_cen)
    );
    assign red   = vidsync_rgb[23:16];
    assign green = vidsync_rgb[15:8];
    assign blue  = vidsync_rgb[7:0];

    wire [7:0] perf_view;
    megaphx_perfmon u_perfmon(
        .clk(clk), .rst(rst), .lvbl(LVBL),
        .tms_req(cycle_req), .tms_ack(cycle_ack),
        .vram_cs(vram_cs), .vram_ok(vram_ok), .scan_cs(vram_scan_cs), .scan_ok(vram_scan_ok),
        .host_req(tms_host_req), .host_ack(tms_host_ack),
        .scr_pulse(scr_pulse), .scr_addr(scr_srfaddr),
        .sel(debug_bus[3:0]), .peak(debug_bus[6]), .clr(debug_bus[7]),
        .view(perf_view)
    );

    reg        dm_die_q = 1'b0, dm_ev_q = 1'b0, dm_ev_seen = 1'b0;
    reg [15:0] dm_vc_q = 16'd0, dm_vc_set = 16'd0, dm_worst_vc = 16'd0, dm_nint = 16'd0;
    reg [7:0]  dm_lat = 8'd0, dm_lat_max = 8'd0, dm_n8 = 8'd0, dm_n40 = 8'd0, dm_n8ev = 8'd0;
    reg [31:0] dm_pc_set = 32'd0, dm_worst_pc = 32'd0, dm_worst_pc_end = 32'd0;
    reg [7:0]  dm_ev_n = 8'd0, dm_ev_max = 8'd0;
    reg [17:0] dm_ev_cyc = 18'd0;
    wire       dm_clr = debug_bus[7];
    always @(posedge clk) begin
        dm_die_q <= dbg_die;
        dm_vc_q  <= dbg_vcount;
        dm_ev_q  <= dbg_evict;

        if (dbg_die && !dm_die_q) begin
            dm_lat <= 8'd0; dm_pc_set <= tms_pc; dm_vc_set <= dbg_vcount; dm_ev_seen <= dbg_evict;
        end else if (dbg_die) begin
            if (dbg_vcount != dm_vc_q && dm_lat != 8'hff) dm_lat <= dm_lat + 8'd1;
            if (dbg_evict) dm_ev_seen <= 1'b1;
        end
        if (!dbg_die && dm_die_q) begin
            dm_nint <= dm_nint + 16'd1;
            if (dm_lat > dm_lat_max) begin
                dm_lat_max <= dm_lat; dm_worst_vc <= dm_vc_set; dm_worst_pc <= dm_pc_set; dm_worst_pc_end <= tms_pc;
            end
            if (dm_lat >= 8'd8  && dm_n8  != 8'hff) dm_n8  <= dm_n8  + 8'd1;
            if (dm_lat >= 8'd40 && dm_n40 != 8'hff) dm_n40 <= dm_n40 + 8'd1;
            if (dm_lat >= 8'd8  && dm_ev_seen && dm_n8ev != 8'hff) dm_n8ev <= dm_n8ev + 8'd1;
        end

        if (dbg_evict && dm_ev_cyc != 18'h3ffff) dm_ev_cyc <= dm_ev_cyc + 18'd1;
        if (dbg_evict && !dm_ev_q && dm_ev_n != 8'hff) dm_ev_n <= dm_ev_n + 8'd1;
        if (!dbg_evict && dm_ev_q) begin
            if (dm_ev_cyc[17:10] > dm_ev_max) dm_ev_max <= dm_ev_cyc[17:10];
            dm_ev_cyc <= 18'd0;
        end
        if (rst || dm_clr) begin
            dm_lat_max <= 8'd0; dm_n8 <= 8'd0; dm_n40 <= 8'd0; dm_n8ev <= 8'd0; dm_nint <= 16'd0;
            dm_worst_vc <= 16'd0; dm_worst_pc <= 32'd0; dm_worst_pc_end <= 32'd0; dm_ev_n <= 8'd0; dm_ev_max <= 8'd0;
        end
    end

    wire        wr_int = (dbg_iowr && dbg_iowr_idx == 5'h0a) || (dbg_iowr2 && dbg_iowr2_idx == 5'h0a);
    wire [15:0] wr_int_d = (dbg_iowr2 && dbg_iowr2_idx == 5'h0a) ? dbg_iowr2_data : dbg_iowr_data;
    wire        wr_tap = (dbg_iowr && dbg_iowr_idx == 5'h1b) || (dbg_iowr2 && dbg_iowr2_idx == 5'h1b);
    wire        wr_adr = (dbg_iowr && dbg_iowr_idx == 5'h1e) || (dbg_iowr2 && dbg_iowr2_idx == 5'h1e);
    wire        wr_ctl = (dbg_iowr && dbg_iowr_idx == 5'h08) || (dbg_iowr2 && dbg_iowr2_idx == 5'h08);
    wire [15:0] wr_ctl_d = (dbg_iowr2 && dbg_iowr2_idx == 5'h08) ? dbg_iowr2_data : dbg_iowr_data;
    reg        dk_lvbl_q = 1'b1;
    wire       dk_fend = dk_lvbl_q & ~LVBL;
    reg [7:0]  dk_line = 8'd0, dk_dline = 8'hff, dk_dline_prev = 8'hff, dk_live_dline = 8'hff;
    reg [13:0] dk_prev = 14'd0, dk_step = 14'd0, dk_page = 14'd0;
    reg [3:0]  dk_disc = 4'd0, dk_disc_prev = 4'd0;
    reg [2:0]  dk_npul = 3'd0, dk_npul_prev = 3'd0;
    reg [7:0]  dk_nanom = 8'd0, dk_npanom = 8'd0;
    reg [15:0] dk_wint_vc = 16'd0, dk_wint_val = 16'd0, dk_wtap_vc = 16'd0, dk_wadr_vc = 16'd0;
    reg [3:0]  ds_disc = 4'd0;
    reg [7:0]  ds_dline = 8'd0;
    reg [13:0] ds_page = 14'd0;
    reg [2:0]  ds_npul = 3'd0;
    reg [15:0] ds_wint_vc = 16'd0, ds_wint_val = 16'd0, ds_wtap_vc = 16'd0, ds_wadr_vc = 16'd0;
    always @(posedge clk) begin
        dk_lvbl_q <= LVBL;
        if (wr_int) begin dk_wint_vc <= dbg_vcount; dk_wint_val <= wr_int_d; end
        if (wr_tap) dk_wtap_vc <= dbg_vcount;
        if (wr_adr) dk_wadr_vc <= dbg_vcount;
        if (dbg_dpyint && dk_npul != 3'd7) dk_npul <= dk_npul + 3'd1;
        if (scr_pulse) begin
            dk_prev <= scr_srfaddr;
            if (dk_line != 8'hff) dk_line <= dk_line + 8'd1;
            if (dk_line == 8'd0) dk_page <= scr_srfaddr;
            else if (dk_line == 8'd1) dk_step <= dk_prev - scr_srfaddr;
            else if (scr_srfaddr != dk_prev - dk_step) begin
                if (dk_disc != 4'hf) dk_disc <= dk_disc + 4'd1;
                if (dk_disc == 4'd0) dk_dline <= dk_line;
            end
        end
        if (dk_fend) begin
            dk_live_dline <= dk_dline;
            dk_disc_prev  <= dk_disc;  dk_dline_prev <= dk_dline;  dk_npul_prev <= dk_npul;
            if ((dk_disc != dk_disc_prev || dk_dline != dk_dline_prev) && dk_disc_prev == 4'd1) begin
                if (dk_nanom != 8'hff) dk_nanom <= dk_nanom + 8'd1;
                ds_disc <= dk_disc; ds_dline <= dk_dline; ds_page <= dk_page; ds_npul <= dk_npul;
                ds_wint_vc <= dk_wint_vc; ds_wint_val <= dk_wint_val; ds_wtap_vc <= dk_wtap_vc; ds_wadr_vc <= dk_wadr_vc;
            end
            if (dk_npul != dk_npul_prev && dk_npul_prev == 3'd2 && dk_npanom != 8'hff) dk_npanom <= dk_npanom + 8'd1;
            dk_line <= 8'd0; dk_disc <= 4'd0; dk_dline <= 8'hff; dk_npul <= {2'd0, dbg_dpyint};
        end
        if (rst || dm_clr) begin
            dk_nanom <= 8'd0; dk_npanom <= 8'd0; ds_disc <= 4'd0; ds_dline <= 8'd0; ds_page <= 14'd0; ds_npul <= 3'd0;
            ds_wint_vc <= 16'd0; ds_wint_val <= 16'd0; ds_wtap_vc <= 16'd0; ds_wadr_vc <= 16'd0;
        end
    end

    reg        de_env = 1'b1;
    reg [15:0] de_dpyint = 16'hffff, de_vc_q = 16'd0, de_off_vc = 16'd0;
    reg [7:0]  de_off_len = 8'd0, de_off_max = 8'd0, de_nlost = 8'd0, de_lost_int = 8'd0, de_lost_len = 8'd0;
    reg [15:0] de_lost_pc = 16'd0;
    always @(posedge clk) begin
        de_vc_q <= dbg_vcount;
        if (wr_int) de_dpyint <= wr_int_d;
        if (wr_ctl) begin
            de_env <= wr_ctl_d[15];
            if (!wr_ctl_d[15] && de_env) begin de_off_vc <= dbg_vcount; de_off_len <= 8'd0; end
        end
        if (dbg_vcount != de_vc_q) begin
            if (!de_env && de_off_len != 8'hff) de_off_len <= de_off_len + 8'd1;
            if (!de_env && dbg_vcount == de_dpyint) begin
                if (de_nlost != 8'hff) de_nlost <= de_nlost + 8'd1;
                de_lost_int <= de_dpyint[7:0]; de_lost_pc <= tms_pc[15:0]; de_lost_len <= de_off_len;
            end
        end
        if (!de_env && de_off_len > de_off_max) de_off_max <= de_off_len;
        if (rst || dm_clr) begin
            de_nlost <= 8'd0; de_off_max <= 8'd0; de_lost_int <= 8'd0; de_lost_pc <= 16'd0; de_lost_len <= 8'd0;
        end
    end

    reg        dw_req_q = 1'b0, dw_ev_q = 1'b0, dw_ph_q = 1'b0;
    reg [7:0]  dw_mtr = 8'd0, dw_rtm = 8'd0, dw_ev = 8'd0, dw_ph = 8'd0;
    reg [19:0] dw_wait = 20'd0;
    reg [15:0] dw_pc = 16'd0;
    reg [7:0]  dx_len = 8'd0, dx_mtr = 8'd0, dx_rtm = 8'd0, dx_ev = 8'd0, dx_ph = 8'd0, dx_wait = 8'd0;
    reg [15:0] dx_pc = 16'd0;
    function [7:0] inc8(input [7:0] v); inc8 = (v == 8'hff) ? v : v + 8'd1; endfunction
    always @(posedge clk) begin
        dw_req_q <= cycle_req; dw_ev_q <= dbg_evict; dw_ph_q <= dbg_phys;
        if (wr_ctl && !wr_ctl_d[15] && de_env) begin
            dw_mtr <= 8'd0; dw_rtm <= 8'd0; dw_ev <= 8'd0; dw_ph <= 8'd0; dw_wait <= 20'd0; dw_pc <= tms_pc[15:0];
        end else if (!de_env) begin
            if (cycle_req && !dw_req_q && cycle_kind == LOCAL_CYCLE_PIXEL_MTR) dw_mtr <= inc8(dw_mtr);
            if (cycle_req && !dw_req_q && cycle_kind == LOCAL_CYCLE_PIXEL_RTM) dw_rtm <= inc8(dw_rtm);
            if (dbg_evict && !dw_ev_q) dw_ev <= inc8(dw_ev);
            if (dbg_phys && !dw_ph_q) dw_ph <= inc8(dw_ph);
            if (cycle_req && !cycle_ack && dw_wait != 20'hfffff) dw_wait <= dw_wait + 20'd1;
        end
        if (wr_ctl && wr_ctl_d[15] && !de_env && de_off_len >= dx_len) begin
            dx_len <= de_off_len; dx_mtr <= dw_mtr; dx_rtm <= dw_rtm; dx_ev <= dw_ev; dx_ph <= dw_ph;
            dx_wait <= dw_wait[19:12]; dx_pc <= dw_pc;
        end
        if (rst || dm_clr) begin
            dx_len <= 8'd0; dx_mtr <= 8'd0; dx_rtm <= 8'd0; dx_ev <= 8'd0; dx_ph <= 8'd0; dx_wait <= 8'd0; dx_pc <= 16'd0;
        end
    end

    reg        hl_run = 1'b0;
    reg [15:0] hl_pvc = 16'd0;
    reg [7:0]  hl_max = 8'd0, hl_late = 8'd0, hl_miss = 8'd0, hl_lval = 8'd0, hl_nh = 8'd0, hl_nt = 8'd0, hl_maxe0 = 8'd0;
    reg [15:0] hl_lvc = 16'd0;
    wire [15:0] hl_lat = (dbg_vcount >= hl_pvc) ? dbg_vcount - hl_pvc : dbg_vcount + 16'd314 - hl_pvc;
    wire [7:0]  hl_lat8 = (hl_lat > 16'd255) ? 8'hff : hl_lat[7:0];
    always @(posedge clk) begin
        if (dbg_dpyint) begin
            if (hl_run && hl_miss != 8'hff) hl_miss <= hl_miss + 8'd1;
            hl_run <= 1'b1; hl_pvc <= dbg_vcount;
        end else if (wr_int) begin
            if (dbg_iowr_host) begin if (hl_nh != 8'hff) hl_nh <= hl_nh + 8'd1; end
            else if (hl_nt != 8'hff) hl_nt <= hl_nt + 8'd1;
            if (hl_run) begin
                if (hl_lat8 > hl_max) hl_max <= hl_lat8;
                if (hl_pvc[8:0] == 9'h0e0 && hl_lat8 > hl_maxe0) hl_maxe0 <= hl_lat8;
            end
            hl_run <= 1'b0;
            if (wr_int_d > hl_pvc && dbg_vcount >= wr_int_d) begin
                if (hl_late != 8'hff) hl_late <= hl_late + 8'd1;
                hl_lval <= wr_int_d[7:0]; hl_lvc <= dbg_vcount;
            end
        end
        if (rst || dm_clr) begin
            hl_max <= 8'd0; hl_late <= 8'd0; hl_miss <= 8'd0; hl_lval <= 8'd0; hl_lvc <= 16'd0;
            hl_nh <= 8'd0; hl_nt <= 8'd0; hl_maxe0 <= 8'd0;
        end
    end

    reg [7:0] debug_view_r;
    always @(posedge clk) begin
        case (debug_bus)

            8'h00:   debug_view_r <= 8'h00;
            8'h30:   debug_view_r <= dm_lat_max;
            8'h31:   debug_view_r <= dm_n8;
            8'h32:   debug_view_r <= dm_n40;
            8'h33:   debug_view_r <= dm_worst_vc[7:0];
            8'h34:   debug_view_r <= dm_worst_vc[15:8];
            8'h35:   debug_view_r <= dm_worst_pc[7:0];
            8'h36:   debug_view_r <= dm_worst_pc[15:8];
            8'h37:   debug_view_r <= dm_worst_pc[23:16];
            8'h38:   debug_view_r <= dm_worst_pc[31:24];
            8'h39:   debug_view_r <= dm_ev_n;
            8'h3a:   debug_view_r <= dm_ev_max;
            8'h3b:   debug_view_r <= dm_nint[7:0];
            8'h3c:   debug_view_r <= dm_nint[15:8];
            8'h3d:   debug_view_r <= dm_n8ev;
            8'h3e:   debug_view_r <= {6'd0, dbg_evict, dbg_die};
            8'h3f:   debug_view_r <= dm_worst_pc_end[15:8];
            8'h40:   debug_view_r <= dk_nanom;
            8'h41:   debug_view_r <= dk_npanom;
            8'h42:   debug_view_r <= {4'd0, ds_disc};
            8'h43:   debug_view_r <= ds_dline;
            8'h44:   debug_view_r <= ds_page[7:0];
            8'h45:   debug_view_r <= {2'd0, ds_page[13:8]};
            8'h46:   debug_view_r <= {5'd0, ds_npul};
            8'h47:   debug_view_r <= dk_live_dline;
            8'h48:   debug_view_r <= ds_wint_vc[7:0];
            8'h49:   debug_view_r <= ds_wint_vc[15:8];
            8'h4a:   debug_view_r <= ds_wint_val[7:0];
            8'h4b:   debug_view_r <= ds_wint_val[15:8];
            8'h4c:   debug_view_r <= ds_wtap_vc[7:0];
            8'h4d:   debug_view_r <= ds_wtap_vc[15:8];
            8'h4e:   debug_view_r <= ds_wadr_vc[7:0];
            8'h4f:   debug_view_r <= ds_wadr_vc[15:8];
            8'h50:   debug_view_r <= de_nlost;
            8'h51:   debug_view_r <= de_off_vc[7:0];
            8'h52:   debug_view_r <= de_off_vc[15:8];
            8'h53:   debug_view_r <= de_off_max;
            8'h54:   debug_view_r <= de_lost_int;
            8'h55:   debug_view_r <= de_lost_pc[15:8];
            8'h56:   debug_view_r <= de_lost_pc[7:0];
            8'h57:   debug_view_r <= de_lost_len;
            8'h58:   debug_view_r <= dx_len;
            8'h59:   debug_view_r <= dx_mtr;
            8'h5a:   debug_view_r <= dx_rtm;
            8'h5b:   debug_view_r <= dx_ev;
            8'h5c:   debug_view_r <= dx_ph;
            8'h5d:   debug_view_r <= dx_wait;
            8'h5e:   debug_view_r <= dx_pc[15:8];
            8'h5f:   debug_view_r <= dx_pc[7:0];
            8'h70:   debug_view_r <= hl_max;
            8'h71:   debug_view_r <= hl_late;
            8'h72:   debug_view_r <= hl_miss;
            8'h73:   debug_view_r <= hl_lval;
            8'h74:   debug_view_r <= hl_lvc[15:8];
            8'h75:   debug_view_r <= hl_lvc[7:0];
            8'h76:   debug_view_r <= hl_nh;
            8'h77:   debug_view_r <= hl_nt;
            8'h78:   debug_view_r <= hl_maxe0;
            8'h01:   debug_view_r <= d_hb[7:0];
            8'h02:   debug_view_r <= d_hb[15:8];
            8'h04:   debug_view_r <= tms_pc[7:0];
            8'h05:   debug_view_r <= tms_pc[15:8];
            8'h06:   debug_view_r <= tms_pc[23:16];
            8'h07:   debug_view_r <= tms_pc[31:24];
            8'h08:   debug_view_r <= cpu_addr_dbg[8:1];
            8'h09:   debug_view_r <= cpu_addr_dbg[16:9];
            8'h0a:   debug_view_r <= {1'b0, cpu_addr_dbg[23:17]};
            8'h0b:   debug_view_r <= d_flags[7:0];
            8'h0c:   debug_view_r <= d_flags[15:8];
            8'h0e:   debug_view_r <= d_rst_ms[7:0];
            8'h0f:   debug_view_r <= d_rst_ms[15:8];
            8'h10:   debug_view_r <= d_rst_cnt[7:0];
            8'h11:   debug_view_r <= d_rst_cnt[15:8];
            8'h12:   debug_view_r <= d_run_ms[7:0];
            8'h13:   debug_view_r <= d_run_ms[15:8];
            default: debug_view_r <= (debug_bus[5:4] == 2'b10) ? perf_view : 8'h00;
        endcase
    end
    assign debug_view = debug_view_r;

endmodule
`default_nettype wire
