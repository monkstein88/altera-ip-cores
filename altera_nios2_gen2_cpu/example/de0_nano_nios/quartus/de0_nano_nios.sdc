# Timing constraints for the Nios II test system on the DE0-Nano.
# The JTAG clock (altera_reserved_tck) is constrained by Quartus's JTAG hub
# (sld_hub: 10 MHz, in its own asynchronous group). The CPU's generated .sdc
# only cuts the paths between the debug module and the JTAG logic.
create_clock -name CLOCK_50 -period 20.000 [get_ports CLOCK_50]
derive_clock_uncertainty

# KEY is asynchronous to the clock and is synchronised inside the system.
# LED drives LEDs: nothing samples them.
set_false_path -from [get_ports {KEY[*]}] -to [all_registers]
set_false_path -from * -to [get_ports {LED[*]}]
