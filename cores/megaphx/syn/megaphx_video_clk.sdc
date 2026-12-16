create_clock -name vclk_i -period 291.667 \
  [get_registers {emu:emu|jtmegaphx_game_sdram:u_game|jtmegaphx_game:u_game|megaphx_vclk_gen:u_vclk_gen|vclk_r}]

# Quartus coloco y ruteo TODO ese dominio, en el .rbf ya probado en placa (setup +0,303/hold +0,230 ns

create_clock -name vclk2x_i -period 145.833 \
  [get_registers {emu:emu|jtmegaphx_game_sdram:u_game|jtmegaphx_game:u_game|megaphx_vclk_gen:u_vclk_gen|vclk2x_r}]

derive_clock_uncertainty

set_false_path -to [get_registers {*megaphx_video_cdc_bridge:u_cdc_bridge|rgb_q1*}]
set_false_path -to [get_registers {*megaphx_video_cdc_bridge:u_cdc_bridge|hs_q1}]
set_false_path -to [get_registers {*megaphx_video_cdc_bridge:u_cdc_bridge|vs_q1}]
set_false_path -to [get_registers {*megaphx_video_cdc_bridge:u_cdc_bridge|hb_q1}]
set_false_path -to [get_registers {*megaphx_video_cdc_bridge:u_cdc_bridge|vb_q1}]
set_false_path -to [get_registers {*megaphx_video_cdc_bridge:u_cdc_bridge|vpt_q1}]

set_false_path -to [get_registers {*megaphx_video_top:u_video|hsync_2x_q1}]
set_false_path -to [get_registers {*megaphx_video_top:u_video|vsync_2x_q1}]
set_false_path -to [get_registers {*megaphx_video_top:u_video|hblank_2x_q1}]
set_false_path -to [get_registers {*megaphx_video_top:u_video|vblank_2x_q1}]

set_false_path -to [get_registers {*megaphx_video_line_buffer:u_line_buffer|rd_buf_sel_meta_q}]

set_false_path -to [get_registers {*megaphx_video_cdc_bridge:u_cdc_bridge|vlv_q1}]
