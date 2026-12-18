# Builds nios_sys.qsys for the Terasic DE0-Nano: 50 MHz clock, Nios II/f, 32 KB on-chip RAM,
# JTAG UART, system ID, a 1 ms timer and an 8-bit output for the LEDs.
# Run by ../build.sh (qsys-script); nios_sys.qsys is its saved result.
package require -exact qsys 18.1
create_system nios_sys
set_project_property DEVICE_FAMILY "Cyclone IV E"
set_project_property DEVICE EP4CE22F17C6

add_instance clk_0 clock_source
set_instance_parameter_value clk_0 clockFrequency 50000000.0
set_instance_parameter_value clk_0 resetSynchronousEdges DEASSERT

add_instance cpu altera_nios2_gen2
set_instance_parameter_value cpu impl Fast

# 32 KB is half of the EP4CE22's 66 M9K blocks; the rest is left for the CPU's
# caches and register file and the JTAG UART's FIFOs.
add_instance onchip_ram altera_avalon_onchip_memory2
set_instance_parameter_value onchip_ram memorySize 32768.0
set_instance_parameter_value onchip_ram dataWidth 32

add_instance jtag_uart altera_avalon_jtag_uart
add_instance sysid altera_avalon_sysid_qsys
set_instance_parameter_value sysid id 0x12345678

add_instance timer altera_avalon_timer
set_instance_parameter_value timer period 1
set_instance_parameter_value timer periodUnits MSEC

add_instance pio_led altera_avalon_pio
set_instance_parameter_value pio_led direction Output
set_instance_parameter_value pio_led width 8

foreach i {cpu jtag_uart sysid timer pio_led} {
  add_connection clk_0.clk $i.clk
  add_connection clk_0.clk_reset $i.reset
}
add_connection clk_0.clk onchip_ram.clk1
add_connection clk_0.clk_reset onchip_ram.reset1
add_connection cpu.debug_reset_request cpu.reset
add_connection cpu.debug_reset_request onchip_ram.reset1
foreach i {jtag_uart sysid timer pio_led} {
  add_connection cpu.debug_reset_request $i.reset
}

foreach m {cpu.data_master cpu.instruction_master} {
  add_connection $m onchip_ram.s1
  add_connection $m cpu.debug_mem_slave
}
add_connection cpu.data_master jtag_uart.avalon_jtag_slave
add_connection cpu.data_master sysid.control_slave
add_connection cpu.data_master timer.s1
add_connection cpu.data_master pio_led.s1

set_connection_parameter_value cpu.data_master/onchip_ram.s1 baseAddress 0x00010000
set_connection_parameter_value cpu.instruction_master/onchip_ram.s1 baseAddress 0x00010000
set_connection_parameter_value cpu.data_master/cpu.debug_mem_slave baseAddress 0x00020800
set_connection_parameter_value cpu.instruction_master/cpu.debug_mem_slave baseAddress 0x00020800
set_connection_parameter_value cpu.data_master/jtag_uart.avalon_jtag_slave baseAddress 0x00021000
set_connection_parameter_value cpu.data_master/sysid.control_slave baseAddress 0x00021008
set_connection_parameter_value cpu.data_master/timer.s1 baseAddress 0x00021020
set_connection_parameter_value cpu.data_master/pio_led.s1 baseAddress 0x00021040
add_connection cpu.irq jtag_uart.irq
set_connection_parameter_value cpu.irq/jtag_uart.irq irqNumber 0
add_connection cpu.irq timer.irq
set_connection_parameter_value cpu.irq/timer.irq irqNumber 1

set_instance_parameter_value cpu resetSlave onchip_ram.s1
set_instance_parameter_value cpu resetOffset 0x0
set_instance_parameter_value cpu exceptionSlave onchip_ram.s1
set_instance_parameter_value cpu exceptionOffset 0x20

set_interface_property clk EXPORT_OF clk_0.clk_in
set_interface_property reset EXPORT_OF clk_0.clk_in_reset
set_interface_property led EXPORT_OF pio_led.external_connection

validate_system
save_system nios_sys.qsys
