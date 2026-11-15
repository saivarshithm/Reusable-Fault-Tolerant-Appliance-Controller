# Vivado Tcl Build Script for P030 - Basys 3

open_project C:/Users/saiva/P030/P030.xpr

set_property top p030_basys3_top [get_filesets sources_1]
update_compile_order -fileset sources_1

# Reset synthesis and implementation runs
reset_run synth_1
reset_run impl_1

# Launch synthesis
puts "--- Launching Synthesis ---"
launch_runs synth_1 -jobs 8
wait_on_run synth_1

set synth_status [get_property STATUS [get_runs synth_1]]
puts "Synth Status: $synth_status"
if {[get_property PROGRESS [get_runs synth_1]] != "100%"} {
    puts "ERROR: Synthesis failed!"
    exit 1
}

# Launch implementation and bitstream generation
puts "--- Launching Implementation & Bitstream ---"
launch_runs impl_1 -to_step write_bitstream -jobs 8
wait_on_run impl_1

set impl_status [get_property STATUS [get_runs impl_1]]
puts "Impl Status: $impl_status"
if {[get_property PROGRESS [get_runs impl_1]] != "100%"} {
    puts "ERROR: Implementation failed!"
    exit 1
}

puts "SUCCESS: Bitstream generated successfully!"

open_run impl_1
report_drc -file C:/Users/saiva/P030/P030.runs/impl_1/p030_drc_report.rpt
report_timing_summary -file C:/Users/saiva/P030/P030.runs/impl_1/p030_timing_report.rpt
report_utilization -file C:/Users/saiva/P030/P030.runs/impl_1/p030_utilization_report.rpt

puts "Done generating reports."
exit 0
