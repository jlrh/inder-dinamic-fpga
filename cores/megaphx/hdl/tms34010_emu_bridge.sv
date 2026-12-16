`default_nettype none

module tms34010_emu_bridge
  import tms34010_pkg::*;
(
  input  logic              src_clk_i,
  input  logic              src_rst_i,
  input  logic              src_event_i,
  input  logic              src_halt_i,

  input  logic              dst_clk_i,
  input  logic              dst_rst_i,
  input  local_subphase_t   dst_subphase_i,
  input  logic              dst_lclk1_i,
  input  logic              dst_hlda_n_i,

  output logic              hlda_emua_n_o
);

  logic src_request_q;
  logic src_halt_q;
  logic src_ack_sync;

  logic dst_request_sync;
  logic dst_halt_sync;
  logic dst_ack_q;
  logic dst_pulse_wait_q;
  logic dst_pulse_active_q;
  logic dst_halt_phase_q;

  tms34010_sync_bit #(.RESET_VALUE(1'b0)) u_request_sync (
    .clk     (dst_clk_i),
    .rst     (dst_rst_i),
    .async_i (src_request_q),
    .sync_o  (dst_request_sync)
  );

  tms34010_sync_bit #(.RESET_VALUE(1'b0)) u_ack_sync (
    .clk     (src_clk_i),
    .rst     (src_rst_i),
    .async_i (dst_ack_q),
    .sync_o  (src_ack_sync)
  );

  tms34010_sync_bit #(.RESET_VALUE(1'b0)) u_halt_sync (
    .clk     (dst_clk_i),
    .rst     (dst_rst_i),
    .async_i (src_halt_q),
    .sync_o  (dst_halt_sync)
  );

  always_ff @(posedge src_clk_i) begin
    if (src_rst_i) begin
      src_request_q <= 1'b0;
      src_halt_q    <= 1'b0;
    end else begin
      src_halt_q <= src_halt_i;

      if (src_event_i)
        src_request_q <= 1'b1;
      else if (src_ack_sync)
        src_request_q <= 1'b0;
    end
  end

  always_ff @(posedge dst_clk_i) begin
    if (dst_rst_i) begin
      dst_ack_q          <= 1'b0;
      dst_pulse_wait_q   <= 1'b0;
      dst_pulse_active_q <= 1'b0;
      dst_halt_phase_q   <= 1'b0;
    end else begin
      if (dst_subphase_i == LOCAL_PHASE_Q4B)
        dst_halt_phase_q <= dst_halt_sync;

      if (!dst_request_sync) begin
        dst_ack_q        <= 1'b0;
        dst_pulse_wait_q <= 1'b0;
      end else if (!dst_ack_q) begin
        if (dst_pulse_active_q) begin
          if (dst_subphase_i == LOCAL_PHASE_Q2B) begin
            dst_pulse_active_q <= 1'b0;
            dst_ack_q          <= 1'b1;
          end
        end else if (dst_pulse_wait_q) begin
          if (dst_subphase_i == LOCAL_PHASE_Q4B) begin
            dst_pulse_wait_q   <= 1'b0;
            dst_pulse_active_q <= 1'b1;
          end
        end else if (dst_subphase_i == LOCAL_PHASE_Q4B) begin
          dst_pulse_active_q <= 1'b1;
        end else begin
          dst_pulse_wait_q <= 1'b1;
        end
      end
    end
  end

  assign hlda_emua_n_o =
      dst_lclk1_i
      ? !(dst_pulse_active_q || dst_halt_phase_q)
      : dst_hlda_n_i;

endmodule : tms34010_emu_bridge

`default_nettype wire
