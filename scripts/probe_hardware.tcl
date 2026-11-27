open_hw_manager
connect_hw_server -allow_non_jtag
set targets [get_hw_targets -quiet]
if {![llength $targets]} {
    puts "LAB5_NO_JTAG_TARGET"
    close_hw_manager
    exit
}
foreach target $targets {
    puts "JTAG target: $target"
    if {![catch {open_hw_target $target}]} {
        puts "JTAG devices: [get_hw_devices]"
        close_hw_target
    }
}
close_hw_manager
