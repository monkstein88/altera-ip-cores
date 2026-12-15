package require -exact qsys 18.1
create_system nios_f_misc
set_project_property DEVICE_FAMILY "Cyclone V"
set_project_property DEVICE 5CSEMA5F31C6

add_instance clk_0 clock_source
set_instance_parameter_value clk_0 clockFrequency 50000000.0
set_instance_parameter_value clk_0 resetSynchronousEdges DEASSERT

add_instance cpu altera_nios2_gen2
set_instance_parameter_value cpu impl Fast

add_instance onchip_ram altera_avalon_onchip_memory2
set_instance_parameter_value onchip_ram memorySize 32768.0
set_instance_parameter_value onchip_ram dataWidth 32

add_instance jtag_uart altera_avalon_jtag_uart
add_instance sysid altera_avalon_sysid_qsys
set_instance_parameter_value sysid id 0x12345678

foreach i {cpu jtag_uart sysid} {
  add_connection clk_0.clk $i.clk
  add_connection clk_0.clk_reset $i.reset
}
add_connection clk_0.clk onchip_ram.clk1
add_connection clk_0.clk_reset onchip_ram.reset1
add_connection cpu.debug_reset_request cpu.reset
add_connection cpu.debug_reset_request onchip_ram.reset1
add_connection cpu.debug_reset_request jtag_uart.reset
add_connection cpu.debug_reset_request sysid.reset

foreach m {cpu.data_master cpu.instruction_master} {
  add_connection $m onchip_ram.s1
  add_connection $m cpu.debug_mem_slave
}
add_connection cpu.data_master jtag_uart.avalon_jtag_slave
add_connection cpu.data_master sysid.control_slave

set_connection_parameter_value cpu.data_master/onchip_ram.s1 baseAddress 0x00010000
set_connection_parameter_value cpu.instruction_master/onchip_ram.s1 baseAddress 0x00010000
set_connection_parameter_value cpu.data_master/cpu.debug_mem_slave baseAddress 0x00020800
set_connection_parameter_value cpu.instruction_master/cpu.debug_mem_slave baseAddress 0x00020800
set_connection_parameter_value cpu.data_master/jtag_uart.avalon_jtag_slave baseAddress 0x00021000
set_connection_parameter_value cpu.data_master/sysid.control_slave baseAddress 0x00021008
add_connection cpu.irq jtag_uart.irq
set_connection_parameter_value cpu.irq/jtag_uart.irq irqNumber 0

set_instance_parameter_value cpu resetSlave onchip_ram.s1
set_instance_parameter_value cpu resetOffset 0x0
set_instance_parameter_value cpu exceptionSlave onchip_ram.s1
set_instance_parameter_value cpu exceptionOffset 0x20

set_interface_property clk EXPORT_OF clk_0.clk_in
set_interface_property reset EXPORT_OF clk_0.clk_in_reset

set_instance_parameter_value cpu setting_bigEndian true; set_instance_parameter_value cpu setting_branchpredictiontype Static; set_instance_parameter_value cpu icache_burstType Sequential; set_instance_parameter_value cpu dcache_bursts true; set_instance_parameter_value cpu dcache_victim_buf_impl reg; set_instance_parameter_value cpu setting_exportvectors true; set_instance_parameter_value cpu cpuReset true 
validate_system
save_system nios_f_misc.qsys
