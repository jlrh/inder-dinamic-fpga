`default_nettype none
module tms34010_io_regs
  import tms34010_pkg::*;
(
  input  logic                  clk,
  input  logic                  vclk_i,
  input  logic                  rst,
  input  logic                  vclk_rst_i,
  input  logic                  video_hsync_n_i,
  input  logic                  video_vsync_n_i,

  input  logic                  hcs_n_i,
  input  logic                  host_req_i,
  input  logic                  host_we_i,
  input  host_reg_sel_t         host_reg_i,
  input  logic [1:0]            host_be_i,
  input  local_word_t           host_wdata_i,
  output local_word_t           host_rdata_o,
  output logic                  host_ack_o,
  output logic                  host_busy_o,
  output logic                  hint_n_o,
  output logic                  hlt_o,

  output logic                  host_mem_req_o,
  output logic                  host_mem_we_o,
  output logic [ADDR_WIDTH-1:0] host_mem_addr_o,
  output local_word_t           host_mem_wdata_o,
  output logic                  host_mem_is_io_o,
  output local_word_t           host_mem_io_rdata_o,
  input  local_word_t           host_mem_rdata_i,
  input  logic                  host_mem_ack_i,

  input  logic                  req,
  input  logic                  we,
  input  logic [ADDR_WIDTH-1:0] addr,
  input  logic [ADDR_WIDTH-1:0] req_addr_i,
  input  logic [15:0]           wdata,
  input  logic                  req_next_i,
  input  logic [ADDR_WIDTH-1:0] req_next_addr_i,
  input  logic [15:0]           wdata_next_i,

  output logic [15:0]           rdata,
  output logic [15:0]           rdata_next,
  output logic                  is_io,

  output logic [15:0]           psize_o,
  output logic [15:0]           convdp_o,
  output logic [15:0]           convsp_o,
  output logic [15:0]           control_o,
  output logic [15:0]           pmask_o,
  output logic                  pixel_srt_o,
  output logic [15:0]           intenb_o,
  output logic [15:0]           intpend_o,
  output logic [15:0]           hstctlh_o,
  output logic [15:0]           refcnt_o,
  output logic                  refresh_req_o,
  output logic [7:0]            refresh_row_o,
  output logic                  refresh_cbr_o,
  output logic [15:0]           hcount_o,
  output logic [15:0]           vcount_o,
  output logic                  video_hsync_o,
  output logic                  video_vsync_o,
  output logic                  video_hblank_o,
  output logic                  video_vblank_o,
  output logic                  video_blank_o,
  output logic                  video_hsync_oe_o,
  output logic                  video_vsync_oe_o,
  output logic [15:0]           dpyadr_o,
  output logic                  screen_refresh_req_o,
  input  logic                  screen_refresh_ack_i,
  output logic [13:0]           screen_refresh_srfaddr_o,
  output logic [15:0]           screen_refresh_dpytap_o,
  output logic                  screen_refresh_org_o,
  input  logic                  nmi_clear,
  input  logic                  wvp_set,
  input  logic                  dpyint_set,
  input  logic                  lint1_n_i,
  input  logic                  lint2_n_i,

  output logic                  dbg_dpyint_pulse_o,
  output logic                  dbg_iowr_o,
  output logic [IO_REG_IDX_W-1:0] dbg_iowr_idx_o,
  output logic [15:0]           dbg_iowr_data_o,
  output logic                  dbg_iowr2_o,
  output logic [IO_REG_IDX_W-1:0] dbg_iowr2_idx_o,
  output logic [15:0]           dbg_iowr2_data_o,
  output logic                  dbg_iowr_host_o
);

  logic [IO_REG_IDX_W-1:0] idx;
  logic [IO_REG_IDX_W-1:0] req_idx;
  logic [IO_REG_IDX_W-1:0] req_next_idx;
  logic [IO_REG_IDX_W-1:0] cpu_access_idx;
  logic                    req_is_io;
  logic                    req_next_is_io;
  assign is_io = (addr[ADDR_WIDTH-1:ADDR_WIDTH-2] == 2'b11)
              && (addr[ADDR_WIDTH-3:IO_REG_IDX_W+4] == '0);
  assign idx   = addr[IO_REG_IDX_W+3 : 4];
  assign req_is_io =
      (req_addr_i[ADDR_WIDTH-1:ADDR_WIDTH-2] == 2'b11)
      && (req_addr_i[ADDR_WIDTH-3:IO_REG_IDX_W+4] == '0);
  assign req_next_is_io =
      (req_next_addr_i[ADDR_WIDTH-1:ADDR_WIDTH-2] == 2'b11)
      && (req_next_addr_i[ADDR_WIDTH-3:IO_REG_IDX_W+4] == '0);
  assign req_idx = req_addr_i[IO_REG_IDX_W+3 : 4];
  assign req_next_idx = req_next_addr_i[IO_REG_IDX_W+3 : 4];
  assign cpu_access_idx = req ? req_idx : idx;

  logic [15:0] io_reg [0:IO_REG_COUNT-1];

  logic lint1_n_sync;
  logic lint2_n_sync;
  logic [15:0] intpend_value;
  logic        refcnt_load;
  logic        hcount_load;
  logic        vcount_load;
  logic        dpyadr_load;
  logic        video_config_write;
  logic        video_dpyint_pulse;
  logic        host_ctl_we;
  logic [1:0]  host_ctl_be;
  local_word_t host_ctl_wdata;
  local_word_t host_ctl_rdata;
  logic        cpu_host_we;
  host_reg_sel_t cpu_host_reg;
  local_word_t cpu_host_rdata;
  logic        host_indirect_we;
  logic [IO_REG_IDX_W-1:0] host_mem_idx;
  host_reg_sel_t host_mem_host_reg;
  local_word_t host_mem_host_rdata;
  logic        io_write_commit;
  logic        io_write_from_host;
  logic [IO_REG_IDX_W-1:0] io_write_idx;
  local_word_t io_write_data;

  always_comb begin
    cpu_host_reg = HOST_REG_HSTDATA;
    unique case (cpu_access_idx)
      IO_IDX_HSTADRL: cpu_host_reg = HOST_REG_HSTADRL;
      IO_IDX_HSTADRH: cpu_host_reg = HOST_REG_HSTADRH;
      IO_IDX_HSTDATA: cpu_host_reg = HOST_REG_HSTDATA;
      default: ;
    endcase
  end

  assign cpu_host_we = req && we && req_is_io
                    && ((req_idx == IO_IDX_HSTADRL)
                        || (req_idx == IO_IDX_HSTADRH)
                        || (req_idx == IO_IDX_HSTDATA));

  assign host_mem_is_io_o =
      (host_mem_addr_o[ADDR_WIDTH-1:ADDR_WIDTH-2] == 2'b11)
      && (host_mem_addr_o[ADDR_WIDTH-3:IO_REG_IDX_W+4] == '0);
  assign host_mem_idx =
      host_mem_addr_o[IO_REG_IDX_W+3:4];

  always_comb begin
    host_mem_host_reg = HOST_REG_HSTDATA;
    unique case (host_mem_idx)
      IO_IDX_HSTADRL: host_mem_host_reg = HOST_REG_HSTADRL;
      IO_IDX_HSTADRH: host_mem_host_reg = HOST_REG_HSTADRH;
      IO_IDX_HSTDATA: host_mem_host_reg = HOST_REG_HSTDATA;
      default: ;
    endcase
  end

  assign host_indirect_we =
      host_mem_req_o && host_mem_we_o
      && host_mem_is_io_o && host_mem_ack_i
      && ((host_mem_idx == IO_IDX_HSTADRL)
          || (host_mem_idx == IO_IDX_HSTADRH)
          || (host_mem_idx == IO_IDX_HSTDATA));

  always_comb begin
    io_write_commit    = req && we && req_is_io;
    io_write_from_host = 1'b0;
    io_write_idx       = req_idx;
    io_write_data      = wdata;

    if (host_mem_req_o && host_mem_we_o
        && host_mem_is_io_o && host_mem_ack_i) begin
      io_write_commit    = 1'b1;
      io_write_from_host = 1'b1;
      io_write_idx       = host_mem_idx;
      io_write_data      = host_mem_wdata_o;
    end
  end

  assign dbg_dpyint_pulse_o = video_dpyint_pulse;
  assign dbg_iowr_o         = io_write_commit;
  assign dbg_iowr_host_o    = io_write_from_host;
  assign dbg_iowr_idx_o     = io_write_idx;
  assign dbg_iowr_data_o    = io_write_data[15:0];
  assign dbg_iowr2_o        = req && we && req_is_io && req_next_i && req_next_is_io;
  assign dbg_iowr2_idx_o    = req_next_idx;
  assign dbg_iowr2_data_o   = wdata_next_i;

  tms34010_host_if u_host_if (
    .clk           (clk),
    .rst           (rst),
    .host_req_i    (host_req_i),
    .host_we_i     (host_we_i),
    .host_reg_i    (host_reg_i),
    .host_be_i     (host_be_i),
    .host_wdata_i  (host_wdata_i),
    .host_rdata_o  (host_rdata_o),
    .host_ack_o    (host_ack_o),
    .host_busy_o   (host_busy_o),
    .ctl_we_o      (host_ctl_we),
    .ctl_be_o      (host_ctl_be),
    .ctl_wdata_o   (host_ctl_wdata),
    .ctl_rdata_i   (host_ctl_rdata),
    .hstctlh_i     (io_reg[IO_IDX_HSTCTLH]),
    .cpu_we_i      (cpu_host_we),
    .cpu_reg_i     (cpu_host_reg),
    .cpu_wdata_i   (wdata),
    .cpu_rdata_o   (cpu_host_rdata),
    .indirect_io_we_i   (host_indirect_we),
    .indirect_io_reg_i  (host_mem_host_reg),
    .indirect_io_wdata_i(host_mem_wdata_o),
    .indirect_io_rdata_o(host_mem_host_rdata),
    .local_req_o   (host_mem_req_o),
    .local_we_o    (host_mem_we_o),
    .local_addr_o  (host_mem_addr_o),
    .local_wdata_o (host_mem_wdata_o),
    .local_rdata_i (host_mem_rdata_i),
    .local_ack_i   (host_mem_ack_i)
  );

  tms34010_sync_bit #(.RESET_VALUE(1'b1)) u_lint1_sync (
    .clk     (clk),
    .rst     (rst),
    .async_i (lint1_n_i),
    .sync_o  (lint1_n_sync)
  );

  tms34010_sync_bit #(.RESET_VALUE(1'b1)) u_lint2_sync (
    .clk     (clk),
    .rst     (rst),
    .async_i (lint2_n_i),
    .sync_o  (lint2_n_sync)
  );

  assign refcnt_load =
      io_write_commit && (io_write_idx == IO_IDX_REFCNT);
  assign hcount_load =
      io_write_commit && (io_write_idx == IO_IDX_HCOUNT);
  assign vcount_load =
      io_write_commit && (io_write_idx == IO_IDX_VCOUNT);
  assign dpyadr_load =
      io_write_commit && (io_write_idx == IO_IDX_DPYADR);
  assign video_config_write =
      io_write_commit
      && ((io_write_idx == IO_IDX_HESYNC)
          || (io_write_idx == IO_IDX_HEBLNK)
          || (io_write_idx == IO_IDX_HSBLNK)
          || (io_write_idx == IO_IDX_HTOTAL)
          || (io_write_idx == IO_IDX_VESYNC)
          || (io_write_idx == IO_IDX_VEBLNK)
          || (io_write_idx == IO_IDX_VSBLNK)
          || (io_write_idx == IO_IDX_VTOTAL)
          || (io_write_idx == IO_IDX_DPYINT)
          || (io_write_idx == IO_IDX_DPYSTRT)
          || (io_write_idx == IO_IDX_DPYCTL)
          || (io_write_idx == IO_IDX_DPYTAP));

  tms34010_refresh u_refresh (
    .clk          (clk),
    .rst          (rst),
    .rr           (io_reg[IO_IDX_CONTROL][CTRL_RR_HI:CTRL_RR_LO]),
    .refcnt_load  (refcnt_load),
    .refcnt_wdata (io_write_data),
    .refcnt       (refcnt_o),
    .refresh_row  (refresh_row_o),
    .refresh_req  (refresh_req_o)
  );

  assign refresh_cbr_o = io_reg[IO_IDX_CONTROL][CTRL_RM_BIT];
  assign pixel_srt_o = io_reg[IO_IDX_DPYCTL][DPYCTL_SRT_BIT];

  tms34010_video_subsystem u_video_subsystem (
    .core_clk_i       (clk),
    .core_rst_i       (rst),
    .video_clk_i      (vclk_i),
    .video_rst_i      (vclk_rst_i),
    .hsync_n_i        (video_hsync_n_i),
    .vsync_n_i        (video_vsync_n_i),
    .hesync_i         (io_reg[IO_IDX_HESYNC]),
    .heblnk_i         (io_reg[IO_IDX_HEBLNK]),
    .hsblnk_i         (io_reg[IO_IDX_HSBLNK]),
    .htotal_i         (io_reg[IO_IDX_HTOTAL]),
    .vesync_i         (io_reg[IO_IDX_VESYNC]),
    .veblnk_i         (io_reg[IO_IDX_VEBLNK]),
    .vsblnk_i         (io_reg[IO_IDX_VSBLNK]),
    .vtotal_i         (io_reg[IO_IDX_VTOTAL]),
    .dpyint_i         (io_reg[IO_IDX_DPYINT]),
    .dpystart_i       (io_reg[IO_IDX_DPYSTRT]),
    .dpyctl_i         (io_reg[IO_IDX_DPYCTL]),
    .dpytap_i         (io_reg[IO_IDX_DPYTAP]),
    .config_write_i   (video_config_write),
    .hcount_write_i   (hcount_load),
    .hcount_wdata_i   (io_write_data),
    .vcount_write_i   (vcount_load),
    .vcount_wdata_i   (io_write_data),
    .dpyadr_write_i   (dpyadr_load),
    .dpyadr_wdata_i   (io_write_data),
    .hcount_o         (hcount_o),
    .vcount_o         (vcount_o),
    .dpyadr_o         (dpyadr_o),
    .dpyint_pulse_o   (video_dpyint_pulse),
    .hsync_o          (video_hsync_o),
    .vsync_o          (video_vsync_o),
    .hblank_o         (video_hblank_o),
    .vblank_o         (video_vblank_o),
    .blank_o          (video_blank_o),
    .hsync_oe_o       (video_hsync_oe_o),
    .vsync_oe_o       (video_vsync_oe_o),
    .screen_req_o     (screen_refresh_req_o),
    .screen_ack_i     (screen_refresh_ack_i),
    .screen_srfaddr_o (screen_refresh_srfaddr_o),
    .screen_dpytap_o  (screen_refresh_dpytap_o),
    .screen_org_o     (screen_refresh_org_o)
  );

  always_comb begin
    intpend_value = 16'h0000;
    intpend_value[INT_X1_BIT] = ~lint1_n_sync;
    intpend_value[INT_X2_BIT] = ~lint2_n_sync;
    intpend_value[INT_HI_BIT] =
        io_reg[IO_IDX_HSTCTLL][HSTCTL_INTIN_BIT];
    intpend_value[INT_DI_BIT] =
        io_reg[IO_IDX_INTPEND][INT_DI_BIT];
    intpend_value[INT_WV_BIT] =
        io_reg[IO_IDX_INTPEND][INT_WV_BIT];
  end

  always_comb begin
    rdata = 16'h0000;
    if (is_io) begin
      unique case (idx)
        IO_IDX_RESERVED_17,
        IO_IDX_RESERVED_18,
        IO_IDX_RESERVED_19,
        IO_IDX_RESERVED_1A: rdata = 16'h0000;
        IO_IDX_INTPEND: rdata = intpend_value;
        IO_IDX_REFCNT:  rdata = refcnt_o;
        IO_IDX_HCOUNT:  rdata = hcount_o;
        IO_IDX_VCOUNT:  rdata = vcount_o;
        IO_IDX_DPYADR:  rdata = dpyadr_o;
        IO_IDX_HSTADRL,
        IO_IDX_HSTADRH,
        IO_IDX_HSTDATA: rdata = cpu_host_rdata;
        default:        rdata = io_reg[idx];
      endcase
    end
  end

  always_comb begin
    rdata_next = 16'h0000;
    if (is_io && (idx != IO_REG_IDX_W'(IO_REG_COUNT - 1))) begin
      unique case (idx + IO_REG_IDX_W'(1))
        IO_IDX_RESERVED_17,
        IO_IDX_RESERVED_18,
        IO_IDX_RESERVED_19,
        IO_IDX_RESERVED_1A: rdata_next = 16'h0000;
        IO_IDX_INTPEND: rdata_next = intpend_value;
        IO_IDX_REFCNT:  rdata_next = refcnt_o;
        IO_IDX_HCOUNT:  rdata_next = hcount_o;
        IO_IDX_VCOUNT:  rdata_next = vcount_o;
        IO_IDX_DPYADR:  rdata_next = dpyadr_o;

        IO_IDX_HSTADRL,
        IO_IDX_HSTADRH,
        IO_IDX_HSTDATA: rdata_next = 16'h0000;
        default: rdata_next = io_reg[idx + IO_REG_IDX_W'(1)];
      endcase
    end
  end

  always_comb begin
    host_mem_io_rdata_o = 16'h0000;
    if (host_mem_is_io_o) begin
      unique case (host_mem_idx)
        IO_IDX_RESERVED_17,
        IO_IDX_RESERVED_18,
        IO_IDX_RESERVED_19,
        IO_IDX_RESERVED_1A: host_mem_io_rdata_o = 16'h0000;
        IO_IDX_INTPEND: host_mem_io_rdata_o = intpend_value;
        IO_IDX_REFCNT:  host_mem_io_rdata_o = refcnt_o;
        IO_IDX_HCOUNT:  host_mem_io_rdata_o = hcount_o;
        IO_IDX_VCOUNT:  host_mem_io_rdata_o = vcount_o;
        IO_IDX_DPYADR:  host_mem_io_rdata_o = dpyadr_o;
        IO_IDX_HSTADRL,
        IO_IDX_HSTADRH,
        IO_IDX_HSTDATA: host_mem_io_rdata_o = host_mem_host_rdata;
        default:        host_mem_io_rdata_o = io_reg[host_mem_idx];
      endcase
    end
  end

  assign psize_o   = io_reg[IO_IDX_PSIZE];
  assign convdp_o  = io_reg[IO_IDX_CONVDP];
  assign convsp_o  = io_reg[IO_IDX_CONVSP];
  assign control_o = io_reg[IO_IDX_CONTROL];
  assign pmask_o   = io_reg[IO_IDX_PMASK];
  assign intenb_o  = io_reg[IO_IDX_INTENB];
  assign intpend_o = intpend_value;
  assign hstctlh_o = io_reg[IO_IDX_HSTCTLH];
  assign host_ctl_rdata = {
    io_reg[IO_IDX_HSTCTLH][15:8],
    io_reg[IO_IDX_HSTCTLL][7:0]
  };
  assign hint_n_o = ~io_reg[IO_IDX_HSTCTLL][HSTCTL_INTOUT_BIT];
  assign hlt_o    = io_reg[IO_IDX_HSTCTLH][HSTCTL_HLT_BIT];

  always_ff @(posedge clk) begin
    if (rst) begin
      for (int i = 0; i < IO_REG_COUNT; i++) begin
        io_reg[i] <= 16'h0;
      end

      io_reg[IO_IDX_HSTCTLH][HSTCTL_HLT_BIT] <= hcs_n_i;
    end else begin
      if (io_write_commit) begin
        unique case (io_write_idx)
          IO_IDX_CONTROL: begin

            io_reg[IO_IDX_CONTROL] <=
                io_write_data & CONTROL_WRITABLE_MASK;
          end

          IO_IDX_DPYCTL: begin

            io_reg[IO_IDX_DPYCTL] <=
                io_write_data & DPYCTL_WRITABLE_MASK;
          end

          IO_IDX_INTENB: begin

            io_reg[IO_IDX_INTENB] <= io_write_data & INT_SOURCE_MASK;
          end

          IO_IDX_INTPEND: begin

            io_reg[IO_IDX_INTPEND][INT_DI_BIT] <=
                io_reg[IO_IDX_INTPEND][INT_DI_BIT]
                & io_write_data[INT_DI_BIT];
            io_reg[IO_IDX_INTPEND][INT_WV_BIT] <=
                io_reg[IO_IDX_INTPEND][INT_WV_BIT]
                & io_write_data[INT_WV_BIT];
          end

          IO_IDX_HSTCTLL: begin
            if (io_write_from_host) begin

              io_reg[IO_IDX_HSTCTLL][2:0] <= io_write_data[2:0];
              if (io_write_data[HSTCTL_INTIN_BIT])
                io_reg[IO_IDX_HSTCTLL][HSTCTL_INTIN_BIT] <= 1'b1;
              if (!io_write_data[HSTCTL_INTOUT_BIT])
                io_reg[IO_IDX_HSTCTLL][HSTCTL_INTOUT_BIT] <= 1'b0;
            end else begin

              io_reg[IO_IDX_HSTCTLL][HSTCTL_INTIN_BIT] <=
                  io_reg[IO_IDX_HSTCTLL][HSTCTL_INTIN_BIT]
                  & io_write_data[HSTCTL_INTIN_BIT];
              io_reg[IO_IDX_HSTCTLL][6:4] <= io_write_data[6:4];
              io_reg[IO_IDX_HSTCTLL][HSTCTL_INTOUT_BIT] <=
                  io_reg[IO_IDX_HSTCTLL][HSTCTL_INTOUT_BIT]
                  | io_write_data[HSTCTL_INTOUT_BIT];
            end
          end

          IO_IDX_HSTCTLH: begin

            io_reg[IO_IDX_HSTCTLH] <=
                io_write_data & HSTCTLH_WRITABLE_MASK;
          end

          IO_IDX_HSTADRL, IO_IDX_HSTADRH, IO_IDX_HSTDATA: begin

          end

          IO_IDX_REFCNT: begin

          end

          IO_IDX_DPYTAP: begin

            io_reg[IO_IDX_DPYTAP] <= io_write_data & DPYTAP_MASK;
          end

          IO_IDX_RESERVED_17,
          IO_IDX_RESERVED_18,
          IO_IDX_RESERVED_19,
          IO_IDX_RESERVED_1A: begin

          end

          IO_IDX_HCOUNT, IO_IDX_VCOUNT, IO_IDX_DPYADR: begin

          end

          default: io_reg[io_write_idx] <= io_write_data;
        endcase
      end

      if (req && we && req_is_io && req_next_i && req_next_is_io) begin
        unique case (req_next_idx)
          IO_IDX_CONTROL:
            io_reg[IO_IDX_CONTROL] <=
                wdata_next_i & CONTROL_WRITABLE_MASK;
          IO_IDX_DPYCTL:
            io_reg[IO_IDX_DPYCTL] <=
                wdata_next_i & DPYCTL_WRITABLE_MASK;
          IO_IDX_INTENB:
            io_reg[IO_IDX_INTENB] <= wdata_next_i & INT_SOURCE_MASK;
          IO_IDX_HSTCTLH:
            io_reg[IO_IDX_HSTCTLH] <=
                wdata_next_i & HSTCTLH_WRITABLE_MASK;
          IO_IDX_DPYTAP:
            io_reg[IO_IDX_DPYTAP] <= wdata_next_i & DPYTAP_MASK;
          IO_IDX_RESERVED_17,
          IO_IDX_RESERVED_18,
          IO_IDX_RESERVED_19,
          IO_IDX_RESERVED_1A,
          IO_IDX_HSTADRL,
          IO_IDX_HSTADRH,
          IO_IDX_HSTDATA,
          IO_IDX_REFCNT,
          IO_IDX_HCOUNT,
          IO_IDX_VCOUNT,
          IO_IDX_DPYADR,
          IO_IDX_INTPEND,
          IO_IDX_HSTCTLL: begin

          end
          default: io_reg[req_next_idx] <= wdata_next_i;
        endcase
      end

      if (host_ctl_we && host_ctl_be[0]) begin
        io_reg[IO_IDX_HSTCTLL][2:0] <= host_ctl_wdata[2:0];
        if (host_ctl_wdata[HSTCTL_INTIN_BIT])
          io_reg[IO_IDX_HSTCTLL][HSTCTL_INTIN_BIT] <= 1'b1;
        if (!host_ctl_wdata[HSTCTL_INTOUT_BIT])
          io_reg[IO_IDX_HSTCTLL][HSTCTL_INTOUT_BIT] <= 1'b0;
      end

      if (host_ctl_we && host_ctl_be[1])
        io_reg[IO_IDX_HSTCTLH] <=
            host_ctl_wdata & HSTCTLH_WRITABLE_MASK;

      if (dpyint_set || video_dpyint_pulse)
        io_reg[IO_IDX_INTPEND][INT_DI_BIT] <= 1'b1;
      if (wvp_set)
        io_reg[IO_IDX_INTPEND][INT_WV_BIT] <= 1'b1;

      if (io_write_commit && !io_write_from_host
          && (io_write_idx == IO_IDX_HSTCTLL)
          && io_write_data[HSTCTL_INTOUT_BIT])
        io_reg[IO_IDX_HSTCTLL][HSTCTL_INTOUT_BIT] <= 1'b1;

      if (nmi_clear
          && !(io_write_commit && (io_write_idx == IO_IDX_HSTCTLH))
          && !(host_ctl_we && host_ctl_be[1]))
        io_reg[IO_IDX_HSTCTLH][HSTCTL_NMI_BIT] <= 1'b0;
    end
  end

endmodule : tms34010_io_regs

`default_nettype wire
