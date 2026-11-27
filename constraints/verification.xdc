create_clock -name sys_clk -period 10.000 [get_ports clk_in]
set_property IOSTANDARD LVCMOS33 [get_ports {clk_in current_state[*] seg_display[*] seg_dp}]
set_false_path -to [get_ports {current_state[*] seg_display[*] seg_dp}]
