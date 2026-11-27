source [file join [file dirname [info script]] project.tcl]
file mkdir $build
set_param general.maxThreads 8

set step [expr {$board_build ? "write_bitstream" : "route_design"}]
set run [get_runs impl_1]
if {[get_property NEEDS_REFRESH $run]} {
    if {[get_property NEEDS_REFRESH [get_runs synth_1]]} {
        reset_run synth_1
    } else {
        reset_run impl_1
    }
}
if {![string match "*$step Complete*" [get_property STATUS $run]]} {
    launch_runs impl_1 -to_step $step -jobs 4
    wait_on_run impl_1
}
if {![string match "*$step Complete*" [get_property STATUS $run]]} {
    error "Implementation failed: [get_property STATUS [get_runs impl_1]]"
}
open_run impl_1
report_timing_summary -report_unconstrained -file [file join $build timing_routed.rpt]
report_utilization -file [file join $build utilization_routed.rpt]
report_power -file [file join $build power_routed.rpt]
report_drc -file [file join $build drc_routed.rpt]

set setup [get_property SLACK [get_timing_paths -delay_type max -max_paths 1]]
set hold [get_property SLACK [get_timing_paths -delay_type min -max_paths 1]]
if {$setup < 0 || $hold < 0} {
    error "Timing requirements not met: WNS=$setup WHS=$hold"
}
if {$board_build} {
    set bit [file join [get_property DIRECTORY $run] fir_lab5_basys3.bit]
    file copy -force $bit [file join $build fir_lab5_basys3.bit]
}
puts "LAB5_IMPLEMENTATION_PASSED part=$part WNS=$setup WHS=$hold"
close_project
