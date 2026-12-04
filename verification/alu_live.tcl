set out [file normalize [lindex $argv 0]]
set mode [lindex $argv 1]
file mkdir $out
set run [file normalize [lindex $argv 2]]
set probes [file join $run alu_board.ltx]
if {![file isfile $probes]} {error "Missing generated probe map $probes"}

open_hw_manager
connect_hw_server
set targets [get_hw_targets -quiet]
if {[llength $targets] != 1} {error "Expected one JTAG target. Found: $targets"}
set target [lindex $targets 0]
set_property PARAM.FREQUENCY 6000000 $target
open_hw_target $target
set devices [get_hw_devices -quiet xc7a100t_*]
if {[llength $devices] != 1} {error "Expected one XC7A100T. Found: [get_hw_devices]"}
set dev [lindex $devices 0]
current_hw_device $dev
puts "BSCAN mask [get_property -quiet BSCAN_SWITCH_USER_MASK $dev]"
set_property PROBES.FILE $probes $dev
set_property FULL_PROBES.FILE $probes $dev
refresh_hw_device $dev
set ila [get_hw_ilas -quiet -of_objects $dev -filter {CELL_NAME == panel_ila}]
if {[llength $ila] != 1} {error "Expected programmed ALU ILA. Found: [get_hw_ilas -of_objects $dev]"}

set probe [get_hw_probes -quiet panel_trace -of_objects $ila]
if {[llength $probe] != 1 || [get_property PROBE_PORT_BIT_COUNT $probe] != 57} {
    error "Expected one ALU panel_trace probe with 57 bits."
}
set_property DISPLAY_RADIX HEX $probe

proc select_trigger {probe bit} {
    set compare [string repeat X 57]
    set index [expr {56 - $bit}]
    set compare [string replace $compare $index $index 1]
    set_property TRIGGER_COMPARE_VALUE "eq57'b$compare" $probe
}

proc save_capture {ila out stem} {
    wait_on_hw_ila -timeout 2 $ila
    set data [upload_hw_ila_data $ila]
    write_hw_ila_data -csv_file [file join $out $stem.csv] $data
    write_hw_ila_data [file join $out $stem.ila] $data
    puts "Saved $stem"
    flush stdout
}

reset_hw_ila $ila
set_property CONTROL.DATA_DEPTH 1024 $ila
set_property CONTROL.TRIGGER_POSITION 128 $ila

if {$mode eq "smoke"} {
    select_trigger $probe 9
    run_hw_ila -trigger_now $ila
    save_capture $ila $out smoke
    close_hw_manager
    return
}

# Require the physical switch bus to change before collecting ALU vectors.
foreach {step nibble} {1 0000 2 1111} {
    set compare "[string repeat X 53]$nibble"
    set_property TRIGGER_COMPARE_VALUE "eq57'b$compare" $probe
    run_hw_ila $ila
    puts "SWITCH CHECK $step: set SW3 SW2 SW1 SW0 to $nibble. Leave both buttons alone."
    flush stdout
    save_capture $ila $out switches_$nibble
}

proc get_trigger_word {path} {
    set input [open $path r]
    set word {}
        gets $input
        gets $input
        while {[gets $input line] >= 0} {
            lassign [split $line ,] sample window trigger hex
            if {$trigger eq "1"} {
                if {[scan $hex %llx word] != 1} {error "Invalid trace word in $path"}
                break
            }
        }
    close $input
    if {$word eq {}} {error "No trigger sample in $path"}
    return $word
}

foreach trial {1 2} {
    select_trigger $probe 8
    run_hw_ila $ila
    puts "RUN $trial RESET: press and release BTN1."
    flush stdout
    save_capture $ila $out run${trial}_reset

    select_trigger $probe 7
    foreach {step label nibbles expected} {
        1 ADD   {1111 1111 0000 0001 0000} 0000
        2 MUL   {1111 1111 1111 1111 0111} FE01
        3 DIV   {0000 0111 0000 0011 1000} 0102
        4 DIV0  {0011 0010 0000 0000 1000} FFFF
    } {
        set field 0
        foreach nibble $nibbles {
            set entry [expr {$field + 1}]
            set_property TRIGGER_COMPARE_VALUE "eq57'b[string repeat X 53]$nibble" $probe
            run_hw_ila $ila
            puts "RUN $trial $label INPUT $entry/5: set SW3 SW2 SW1 SW0 to $nibble. Wait for PRESS."
            flush stdout
            wait_on_hw_ila $ila
            select_trigger $probe 7
            run_hw_ila $ila
            puts "PRESS BTN0 once and release. Keep switches at $nibble."
            flush stdout
            set stem run${trial}_step${step}_input$entry
            save_capture $ila $out $stem
            set word [get_trigger_word [file join $out $stem.csv]]
            set actual [format %04b [expr {$word & 15}]]
            set actual_field [expr {($word >> 4) & 7}]
            if {$actual ne $nibble || $actual_field != $field} {
                error "RUN $trial $label input $entry: expected switches $nibble, captured $actual (entry field $actual_field). Start a fresh run."
            }
            incr field
        }
        # The fifth BTN0 event accepts the opcode and includes the result.
        foreach extension {csv ila} {
            file copy [file join $out $stem.$extension] [file join $out run${trial}_step$step.$extension]
        }
        puts "Captured $label. Expected result 0x$expected."
        flush stdout
    }
}
close_hw_manager
puts "Both runs captured in $out"
