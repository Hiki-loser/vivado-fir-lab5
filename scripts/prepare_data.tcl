set lab [file normalize [file join [file dirname [info script]] ..]]

proc read_coe {path digits count} {
    set file [open $path r]
    set contents [read $file]
    close $file
    if {![regexp -nocase {memory_initialization_radix\s*=\s*16\s*;} $contents] ||
        ![regexp -nocase {memory_initialization_vector\s*=\s*([^;]+)\s*;} $contents -> vector]} {
        error "Invalid hexadecimal COE: $path"
    }
    return [read_hex_words $path $vector $digits $count]
}

proc read_hex_words {path vector digits count} {
    set words [regexp -all -inline {[^,\s]+} $vector]
    if {[llength $words] != $count} {
        error "Expected $count words in $path, found [llength $words]"
    }
    foreach word $words {
        if {[string length $word] != $digits || ![string is xdigit -strict $word]} {
            error "Invalid $digits-digit word in $path: $word"
        }
    }
    return $words
}

proc write_mem {path words} {
    set contents "[join $words \n]\n"
    if {[file exists $path]} {
        set file [open $path r]
        set previous [read $file]
        close $file
        if {$previous eq $contents} {
            return
        }
    }
    set file [open $path w]
    puts -nonewline $file $contents
    close $file
}

set coe [file join $lab FIR_DSP mydata]
set data [file join $lab data]
if {![file isdirectory $coe]} {
    foreach {name digits count} {
        coeff_q016.mem 64 1
        input_q313.mem 80 12
        expected_q88.mem 80 12
    } {
        set path [file join $data $name]
        set file [open $path r]
        set vector [read $file]
        close $file
        read_hex_words $path $vector $digits $count
    }
    return
}

file mkdir $data
set coefficients [read_coe [file join $coe coeff_opt_mem_Q016.coe] 4 32]
if {![string equal -nocase $coefficients [lreverse $coefficients]]} {
    error "Basys 3 build requires symmetric coefficients"
}
write_mem [file join $data coeff_q016.mem] \
    [list [join [lreverse [lrange $coefficients 0 15]] {}]]
write_mem [file join $data input_q313.mem] \
    [read_coe [file join $coe input_opt_mem_320_BRAMQ313.coe] 80 12]
write_mem [file join $data expected_q88.mem] \
    [read_coe [file join $coe expected_output_opt_mem_320_BRAMQ88.coe] 80 12]
