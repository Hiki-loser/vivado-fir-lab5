set lab [file normalize [file join [file dirname [info script]] ..]]
set project_dir [file join $lab FIR_20x32]
set project_file [file join $project_dir FIR_20x32.xpr]
set part xc7a35tcpg236-1
set board_build 1
set xdc [file join $lab constraints basys3.xdc]
set build [file join $lab build]
if {[info exists ::env(LAB5_VERIFY_PART)] && $::env(LAB5_VERIFY_PART) ne ""} {
    set board_build 0
    set part $::env(LAB5_VERIFY_PART)
    set build [file join $build verification]
    set project_dir [file join $build FIR_20x32_check]
    set project_file [file join $project_dir FIR_20x32_check.xpr]
    set xdc [file join $lab constraints verification.xdc]
}

source [file join $lab scripts prepare_data.tcl]
if {![llength [get_parts -quiet $part]]} {
    error "Vivado device support for $part is unavailable"
}

if {[file exists $project_file]} {
    open_project $project_file
    if {[get_property part [current_project]] ne $part} {
        error "Requested part differs from existing check project"
    }
} else {
    file mkdir [file dirname $project_dir]
    create_project [file rootname [file tail $project_file]] $project_dir -part $part
}

add_files -norecurse -fileset sources_1 [list \
    [file join $lab rtl fir_20x32.v] \
    [file join $lab rtl fir_lab5_basys3.v] \
    {*}[glob -directory $data *.mem]]
add_files -norecurse -fileset constrs_1 $xdc
add_files -norecurse -fileset sim_1 [list \
    [file join $lab sim tb_fir_lab5.sv] \
    [file join $lab sim lab5_wave.wcfg]]
set_property top fir_lab5_basys3 [get_filesets sources_1]
set_property top tb_fir_lab5 [get_filesets sim_1]
set_property xsim.simulate.runtime 100us [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
