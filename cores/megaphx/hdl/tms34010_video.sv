`default_nettype none
module tms34010_video
  import tms34010_pkg::*;
(
  input  logic        clk,
  input  logic        rst,

  input  logic [15:0] hesync,
  input  logic [15:0] heblnk,
  input  logic [15:0] hsblnk,
  input  logic [15:0] htotal,

  input  logic [15:0] vesync,
  input  logic [15:0] veblnk,
  input  logic [15:0] vsblnk,
  input  logic [15:0] vtotal,

  input  logic [15:0] dpyint,
  input  logic        display_enable,
  input  logic        noninterlaced,
  input  logic        disable_external_video,
  input  logic        hsync_direction,

  input  logic        hsync_n_i,
  input  logic        vsync_n_i,

  input  logic        hcount_load,
  input  logic [15:0] hcount_wdata,
  input  logic        vcount_load,
  input  logic [15:0] vcount_wdata,

  output logic [15:0] hcount,
  output logic [15:0] vcount,
  output logic        hsync,
  output logic        vsync,
  output logic        hblank,
  output logic        vblank,
  output logic        blank,
  output logic        hsync_oe,
  output logic        vsync_oe,
  output logic        hblank_start,
  output logic        dpyint_pulse,
  output logic        odd_field
);

  logic [15:0] half_line_count;
  logic        hwrap;
  logic        line_start;
  logic        even_to_odd;
  logic        odd_sync_end;
  logic        hsync_n_sync;
  logic        vsync_n_sync;
  logic        hsync_n_prev_q;
  logic        vsync_n_prev_q;
  logic        external_hsync_start;
  logic        external_vsync_start;
  logic        external_odd_field;

  assign half_line_count = {1'b0, htotal[15:1]};
  assign hwrap = (hcount == htotal);
  assign external_hsync_start =
      !disable_external_video && !hsync_direction
      && hsync_n_prev_q && !hsync_n_sync;
  assign external_vsync_start =
      !disable_external_video
      && vsync_n_prev_q && !vsync_n_sync;
  assign line_start =
      (!disable_external_video && !hsync_direction)
      ? (external_hsync_start || hwrap)
      : hwrap;
  assign even_to_odd =
      disable_external_video && !noninterlaced && !odd_field
      && (vcount == vtotal) && (hcount == half_line_count);
  assign odd_sync_end =
      disable_external_video && !noninterlaced && odd_field
      && (vcount == vesync) && (hcount == half_line_count);
  assign external_odd_field =
      (hcount > heblnk) && (hcount <= hsblnk);

  tms34010_sync_bit #(.RESET_VALUE(1'b1)) u_hsync_input_sync (
    .clk     (clk),
    .rst     (rst),
    .async_i (hsync_n_i),
    .sync_o  (hsync_n_sync)
  );

  tms34010_sync_bit #(.RESET_VALUE(1'b1)) u_vsync_input_sync (
    .clk     (clk),
    .rst     (rst),
    .async_i (vsync_n_i),
    .sync_o  (vsync_n_sync)
  );

  always_ff @(posedge clk) begin
    if (rst) begin
      hsync_n_prev_q <= 1'b1;
      vsync_n_prev_q <= 1'b1;
    end else begin
      hsync_n_prev_q <= hsync_n_sync;
      vsync_n_prev_q <= vsync_n_sync;
    end
  end

  always_ff @(posedge clk) begin
    if (rst) begin
      hcount    <= 16'd0;
      vcount    <= 16'd0;
      odd_field <= 1'b0;
    end else begin

      if (noninterlaced)
        odd_field <= 1'b0;

      if (hcount_load) begin
        hcount <= hcount_wdata;
      end else if (line_start) begin
        hcount <= 16'd0;
      end else begin
        hcount <= hcount + 16'd1;
      end

      if (vcount_load) begin
        vcount <= vcount_wdata;
      end else if (!disable_external_video && external_vsync_start) begin

        vcount <= 16'd0;
        if (!noninterlaced)
          odd_field <= external_odd_field;
      end else if (disable_external_video
                   && !hcount_load && even_to_odd) begin

        vcount    <= 16'd0;
        odd_field <= 1'b1;
      end else if (disable_external_video
                   && !hcount_load && odd_sync_end) begin

        vcount <= vcount + 16'd1;
      end else if (!hcount_load && line_start) begin
        if (vcount == vtotal) begin
          vcount <= 16'd0;

          odd_field <= 1'b0;
        end else begin
          vcount <= vcount + 16'd1;
        end
      end
    end
  end

  assign hsync  = (hcount <= hesync);
  assign vsync  = (vcount <= vesync);
  assign hblank = (hcount <= heblnk) || (hcount > hsblnk);
  assign vblank = (vcount <= veblnk) || (vcount > vsblnk);
  assign blank  = !display_enable || hblank || vblank;
  assign hsync_oe = disable_external_video || hsync_direction;
  assign vsync_oe = disable_external_video;
  assign hblank_start = (hcount == hsblnk);

  assign dpyint_pulse =
      display_enable && hblank_start && (vcount == dpyint)
      && !odd_sync_end;

endmodule : tms34010_video

`default_nettype wire
