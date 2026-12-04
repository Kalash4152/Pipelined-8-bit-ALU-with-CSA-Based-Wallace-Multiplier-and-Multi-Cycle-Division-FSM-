read_liberty [file normalize ~/.ciel/ciel/sky130/versions/8afc8346a57fe1ab7934ba5a6056ea8b43078e71/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib]
read_db $::env(INPUT_DB)
set inst [[ord::get_db_block] findInst fanout150]
if {[[$inst getMaster] getName] ne "sky130_fd_sc_hd__clkbuf_1"} {error "unexpected source cell"}
set master [[ord::get_db] findMaster sky130_fd_sc_hd__clkbuf_2]
if {![$inst swapMaster $master]} {error "cell swap failed"}
detailed_placement
check_placement
global_connect
set out $::env(ECO_DIR)
write_db $out/ALU.odb
write_def $out/ALU.def
write_verilog $out/ALU.nl.v
write_verilog -include_pwr_gnd $out/ALU.pnl.v
puts "Resized [$inst getName] to [[$inst getMaster] getName]"
