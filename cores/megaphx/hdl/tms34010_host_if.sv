`default_nettype none

module tms34010_host_if
  import tms34010_pkg::*;
(
  input  logic                      clk,
  input  logic                      rst,

  input  logic                      host_req_i,
  input  logic                      host_we_i,
  input  host_reg_sel_t             host_reg_i,
  input  logic [1:0]                host_be_i,
  input  local_word_t               host_wdata_i,
  output local_word_t               host_rdata_o,
  output logic                      host_ack_o,
  output logic                      host_busy_o,

  output logic                      ctl_we_o,
  output logic [1:0]                ctl_be_o,
  output local_word_t               ctl_wdata_o,
  input  local_word_t               ctl_rdata_i,
  input  local_word_t               hstctlh_i,

  input  logic                      cpu_we_i,
  input  host_reg_sel_t             cpu_reg_i,
  input  local_word_t               cpu_wdata_i,
  output local_word_t               cpu_rdata_o,

  input  logic                      indirect_io_we_i,
  input  host_reg_sel_t             indirect_io_reg_i,
  input  local_word_t               indirect_io_wdata_i,
  output local_word_t               indirect_io_rdata_o,

  output logic                      local_req_o,
  output logic                      local_we_o,
  output logic [ADDR_WIDTH-1:0]     local_addr_o,
  output local_word_t               local_wdata_o,
  input  local_word_t               local_rdata_i,
  input  logic                      local_ack_i
);

  typedef enum logic [0:0] {
    HOST_MEM_IDLE    = 1'b0,
    HOST_MEM_REQUEST = 1'b1
  } host_mem_state_t;

  host_mem_state_t state_q, state_d;

  logic [ADDR_WIDTH-1:0] hstadr_q, hstadr_d;
  local_word_t           hstdata_q, hstdata_d;
  local_word_t           host_rdata_q;

  logic host_seen_q;
  logic host_accept;

  logic [ADDR_WIDTH-1:0] local_addr_q;
  logic                  local_we_q;
  local_word_t           local_wdata_q;
  logic                  incw_after_q;

  logic [ADDR_WIDTH-1:0] host_addr_merged;
  local_word_t           host_data_merged;
  logic                  last_data_byte;
  logic                  last_address_byte;
  logic                  start_addr_read;
  logic                  start_data_read;
  logic                  start_data_write;
  logic                  start_local_cycle;
  logic [ADDR_WIDTH-1:0] incr_read_addr;

  assign host_accept = host_req_i
                    && !host_seen_q
                    && (state_q == HOST_MEM_IDLE);

  assign last_data_byte =
      hstctlh_i[HSTCTL_LBL_BIT] ? host_be_i[0] : host_be_i[1];
  assign last_address_byte =
      hstctlh_i[HSTCTL_LBL_BIT]
        ? ((host_reg_i == HOST_REG_HSTADRL) && host_be_i[0])
        : ((host_reg_i == HOST_REG_HSTADRH) && host_be_i[1]);

  assign start_addr_read = host_accept && host_we_i
                        && last_address_byte;
  assign start_data_read = host_accept && !host_we_i
                        && (host_reg_i == HOST_REG_HSTDATA)
                        && last_data_byte;
  assign start_data_write = host_accept && host_we_i
                         && (host_reg_i == HOST_REG_HSTDATA)
                         && last_data_byte;
  assign start_local_cycle =
      start_addr_read || start_data_read || start_data_write;

  assign incr_read_addr =
      hstctlh_i[HSTCTL_INCR_BIT]
        ? (hstadr_q + ADDR_WIDTH'(LOCAL_WORD_WIDTH))
        : hstadr_q;

  always_comb begin
    host_addr_merged = hstadr_q;
    if (host_reg_i == HOST_REG_HSTADRL) begin
      if (host_be_i[0]) host_addr_merged[7:0]  = host_wdata_i[7:0];
      if (host_be_i[1]) host_addr_merged[15:8] = host_wdata_i[15:8];
    end else if (host_reg_i == HOST_REG_HSTADRH) begin
      if (host_be_i[0]) host_addr_merged[23:16] = host_wdata_i[7:0];
      if (host_be_i[1]) host_addr_merged[31:24] = host_wdata_i[15:8];
    end
    host_addr_merged[LOCAL_WORD_ADDR_LSB-1:0] = '0;

    host_data_merged = hstdata_q;
    if (host_be_i[0]) host_data_merged[7:0]  = host_wdata_i[7:0];
    if (host_be_i[1]) host_data_merged[15:8] = host_wdata_i[15:8];
  end

  always_comb begin
    hstadr_d = hstadr_q;

    if ((state_q == HOST_MEM_REQUEST) && local_ack_i && incw_after_q)
      hstadr_d = local_addr_q + ADDR_WIDTH'(LOCAL_WORD_WIDTH);

    if (cpu_we_i && (cpu_reg_i == HOST_REG_HSTADRL)) begin
      hstadr_d[15:0] = cpu_wdata_i;
      hstadr_d[LOCAL_WORD_ADDR_LSB-1:0] = '0;
    end else if (cpu_we_i && (cpu_reg_i == HOST_REG_HSTADRH)) begin
      hstadr_d[31:16] = cpu_wdata_i;
    end

    if (indirect_io_we_i
        && (indirect_io_reg_i == HOST_REG_HSTADRL)) begin
      hstadr_d[15:0] = indirect_io_wdata_i;
      hstadr_d[LOCAL_WORD_ADDR_LSB-1:0] = '0;
    end else if (indirect_io_we_i
                 && (indirect_io_reg_i == HOST_REG_HSTADRH)) begin
      hstadr_d[31:16] = indirect_io_wdata_i;
    end

    if (host_accept && host_we_i
        && ((host_reg_i == HOST_REG_HSTADRL)
            || (host_reg_i == HOST_REG_HSTADRH))) begin
      hstadr_d = host_addr_merged;
    end else if (start_data_read && hstctlh_i[HSTCTL_INCR_BIT]) begin
      hstadr_d = incr_read_addr;
    end
  end

  always_comb begin
    hstdata_d = hstdata_q;

    if ((state_q == HOST_MEM_REQUEST) && local_ack_i && !local_we_q)
      hstdata_d = local_rdata_i;

    if (cpu_we_i && (cpu_reg_i == HOST_REG_HSTDATA))
      hstdata_d = cpu_wdata_i;

    if (indirect_io_we_i
        && (indirect_io_reg_i == HOST_REG_HSTDATA))
      hstdata_d = indirect_io_wdata_i;

    if (host_accept && host_we_i
        && (host_reg_i == HOST_REG_HSTDATA))
      hstdata_d = host_data_merged;
  end

  always_comb begin
    state_d = state_q;
    unique case (state_q)
      HOST_MEM_IDLE: begin
        if (start_local_cycle) state_d = HOST_MEM_REQUEST;
      end

      HOST_MEM_REQUEST: begin
        if (local_ack_i) state_d = HOST_MEM_IDLE;
      end

      default: state_d = HOST_MEM_IDLE;
    endcase
  end

  always_ff @(posedge clk) begin
    if (rst) state_q <= HOST_MEM_IDLE;
    else     state_q <= state_d;
  end

  always_ff @(posedge clk) begin
    if (rst) begin
      hstadr_q  <= '0;
      hstdata_q <= '0;
    end else begin
      hstadr_q  <= hstadr_d;
      hstdata_q <= hstdata_d;
    end
  end

  always_ff @(posedge clk) begin
    if (rst) begin
      host_seen_q  <= 1'b0;
      host_ack_o   <= 1'b0;
      host_rdata_q <= '0;
    end else begin
      host_ack_o <= host_accept;
      if (!host_req_i) host_seen_q <= 1'b0;
      else if (host_accept) host_seen_q <= 1'b1;

      if (host_accept) begin
        unique case (host_reg_i)
          HOST_REG_HSTADRL: host_rdata_q <= hstadr_q[15:0];
          HOST_REG_HSTADRH: host_rdata_q <= hstadr_q[31:16];
          HOST_REG_HSTDATA: host_rdata_q <= hstdata_q;
          HOST_REG_HSTCTL:  host_rdata_q <= ctl_rdata_i;
          default:          host_rdata_q <= '0;
        endcase
      end
    end
  end

  always_ff @(posedge clk) begin
    if (rst) begin
      local_addr_q  <= '0;
      local_we_q    <= 1'b0;
      local_wdata_q <= '0;
      incw_after_q  <= 1'b0;
    end else if (start_addr_read) begin
      local_addr_q  <= host_addr_merged;
      local_we_q    <= 1'b0;
      local_wdata_q <= '0;
      incw_after_q  <= 1'b0;
    end else if (start_data_read) begin
      local_addr_q  <= incr_read_addr;
      local_we_q    <= 1'b0;
      local_wdata_q <= '0;
      incw_after_q  <= 1'b0;
    end else if (start_data_write) begin
      local_addr_q  <= hstadr_q;
      local_we_q    <= 1'b1;
      local_wdata_q <= host_data_merged;
      incw_after_q  <= hstctlh_i[HSTCTL_INCW_BIT];
    end
  end

  always_comb begin
    cpu_rdata_o = '0;
    unique case (cpu_reg_i)
      HOST_REG_HSTADRL: cpu_rdata_o = hstadr_q[15:0];
      HOST_REG_HSTADRH: cpu_rdata_o = hstadr_q[31:16];
      HOST_REG_HSTDATA: cpu_rdata_o = hstdata_q;
      default: ;
    endcase
  end

  always_comb begin
    indirect_io_rdata_o = '0;
    unique case (indirect_io_reg_i)
      HOST_REG_HSTADRL: indirect_io_rdata_o = hstadr_q[15:0];
      HOST_REG_HSTADRH: indirect_io_rdata_o = hstadr_q[31:16];
      HOST_REG_HSTDATA: indirect_io_rdata_o = hstdata_q;
      default: ;
    endcase
  end

  assign ctl_we_o    = host_accept && host_we_i
                    && (host_reg_i == HOST_REG_HSTCTL);
  assign ctl_be_o    = host_be_i;
  assign ctl_wdata_o = host_wdata_i;

  assign host_rdata_o = host_rdata_q;
  assign host_busy_o  = (state_q != HOST_MEM_IDLE);

  assign local_req_o   = (state_q == HOST_MEM_REQUEST);
  assign local_we_o    = local_we_q;
  assign local_addr_o  = local_addr_q;
  assign local_wdata_o = local_wdata_q;

endmodule : tms34010_host_if

`default_nettype wire
