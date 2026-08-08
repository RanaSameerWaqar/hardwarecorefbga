# Vivado non-project batch synth sketch for Arty A7-35T
create_project q4_cpu ./vivado_q4 -part xc7a35ticsg324-1L -force
add_files [glob ../rtl/pkg/*.sv]
add_files [glob ../rtl/core/*.sv]
add_files [glob ../rtl/mem/*.sv]
add_files [glob ../rtl/host/*.sv]
add_files [glob ../rtl/top/*.sv]
add_files -fileset constrs_1 ../constr/arty_a7_35t.xdc
set_property top q4_arty_a7_top [current_fileset]
set_property file_type {SystemVerilog} [get_files *.sv]
update_compile_order -fileset sources_1
launch_runs synth_1 -jobs 4
wait_on_run synth_1
puts "SYNTH_DONE [get_property STATUS [get_runs synth_1]]"
