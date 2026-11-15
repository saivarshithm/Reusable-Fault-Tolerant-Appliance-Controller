# Vivado Simulation Script for tb_p030_basys3

open_project C:/Users/saiva/P030/P030.xpr

set_property top tb_p030_basys3 [get_filesets sim_1]
set_property top_lib xil_defaultlib [get_filesets sim_1]
update_compile_order -fileset sim_1

puts "--- Launching Behavioral Simulation ---"
launch_simulation
run all
puts "--- Simulation Complete ---"
exit 0
