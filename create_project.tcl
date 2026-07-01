create_project -force picouC_ATtiny204 ./picouC_ATtiny204 -part xc7a35tcpg236-1

# ---- RTL Sources ----
add_files -norecurse {
    ./src/rtl/picorv32.v
    ./src/rtl/spi_master.v
    ./src/rtl/i2c_master.v
    ./src/rtl/uart.v
    ./src/rtl/top.v
}
set_property top top [current_fileset]

# ---- Constraints ----
add_files -fileset constrs_1 -norecurse ./src/xdc/basys3.xdc

# ---- Simulation Sources ----
add_files -fileset sim_1 -norecurse ./src/tb/tb_top.v

# Set tb_top.v file type to SystemVerilog (required for automatic tasks, join_any, etc.)
set_property file_type SystemVerilog [get_files ./src/tb/tb_top.v]

# Set tb_top as simulation top module
set_property top tb_top [get_filesets sim_1]
set_property top_lib xil_defaultlib [get_filesets sim_1]

# ---- Copy firmware.mem to sim working directory ----
# The xsim simulator uses a relative path for $readmemh, so we pre-copy it
set sim_dir "./picouC_ATtiny204/picouC_ATtiny204.sim/sim_1/behav/xsim"
file mkdir $sim_dir
if {[file exists "./firmware/firmware.mem"]} {
    file copy -force "./firmware/firmware.mem" $sim_dir
    puts "firmware.mem copied to xsim directory."
} else {
    puts "WARNING: firmware/firmware.mem not found. Run firmware/build.bat first, then re-source this script."
}

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts ""
puts "================================================"
puts " Project created successfully!"
puts " tb_top is set as the simulation top module."
puts " Run:  launch_simulation"
puts "================================================"

