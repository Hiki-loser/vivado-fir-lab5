set_property -dict {PACKAGE_PIN W5 IOSTANDARD LVCMOS33} [get_ports clk_in]
create_clock -name sys_clk -period 10.000 [get_ports clk_in]

set_property PACKAGE_PIN U16 [get_ports {current_state[0]}]
set_property PACKAGE_PIN E19 [get_ports {current_state[1]}]
set_property PACKAGE_PIN U19 [get_ports {current_state[2]}]
set_property PACKAGE_PIN U2 [get_ports {seg_display[7]}]
set_property PACKAGE_PIN U4 [get_ports {seg_display[8]}]
set_property PACKAGE_PIN V4 [get_ports {seg_display[9]}]
set_property PACKAGE_PIN W4 [get_ports {seg_display[10]}]
set_property PACKAGE_PIN W7 [get_ports {seg_display[6]}]
set_property PACKAGE_PIN W6 [get_ports {seg_display[5]}]
set_property PACKAGE_PIN U8 [get_ports {seg_display[4]}]
set_property PACKAGE_PIN V8 [get_ports {seg_display[3]}]
set_property PACKAGE_PIN U5 [get_ports {seg_display[2]}]
set_property PACKAGE_PIN V5 [get_ports {seg_display[1]}]
set_property PACKAGE_PIN U7 [get_ports {seg_display[0]}]
set_property PACKAGE_PIN V7 [get_ports seg_dp]

# Status LEDs and the seven-segment display have no external capture clock.
set indicators [get_ports {current_state[*] seg_display[*] seg_dp}]
set_property -dict {IOSTANDARD LVCMOS33 DRIVE 8 SLEW SLOW} $indicators
set_false_path -to $indicators

set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property CFGBVS VCCO [current_design]
