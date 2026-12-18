`timescale 1ns/1ps

// =============================================================================
// de0_nano_nios_top.sv
//
// Board wrapper for the Nios II test system on the Terasic DE0-Nano (Intel
// Cyclone IV E, EP4CE22F17C6). Everything of interest is inside the Platform
// Designer system; this file only connects it to the board's pins.
//
//   CLOCK_50   the board's 50 MHz oscillator, used directly as the system clock
//   KEY[0]     system reset. The push-buttons read 0 while pressed, which is
//              the polarity the system's reset input wants. Platform Designer
//              synchronises the release to the clock.
//   KEY[1]     not used
//   LED[7:0]   driven by software through the system's 8-bit output port
// =============================================================================

module de0_nano_nios_top (
    input  logic        CLOCK_50,
    input  logic [1:0]  KEY,
    output logic [7:0]  LED
);

    nios_sys u_sys (
        .clk_clk       (CLOCK_50),
        .reset_reset_n (KEY[0]),
        .led_export    (LED)
    );

endmodule
