# Nios II/f test system (DE1-SoC FPGA)

A small [Platform Designer](qsys/build_system.tcl) system around the Nios II core in this component, for
the Cyclone V FPGA on Terasic's **DE1-SoC** (`5CSEMA5F31C6`): a 50 MHz clock, a Nios II/**f**, 32 KB of
on-chip RAM, a JTAG UART and a system ID.

It answers one question: **does the core still generate and compile in a Quartus that no longer ships it?**
It is a build test, not a board demo. The top level is the Platform Designer system itself, no board pins
are assigned, there is no software, and it has not been run on hardware.

## Building it

```bash
./build.sh          # Platform Designer system, then the Quartus compile
./build.sh qsys     # just the system
./build.sh clean    # remove build output
```

- Needs Quartus 25.1 Standard on Linux, expected at `/opt/altera/25.1std` (set `QUARTUS_ROOT` if
  yours is elsewhere). Quartus 18.1 Standard works too: `QUARTUS_ROOT=/opt/intelFPGA/18.1 ./build.sh`.
- The script finds the CPU through the component's `nios2_legacy.ipx`, whatever your global IP search
  path says. If your search path also contains the component, Platform Designer lists it twice; the
  script's own path comes first.
- `qsys/nios_sys.qsys` is the saved system, so it also opens in the Platform Designer GUI.
  `qsys/build_system.tcl` builds it from scratch.

## What to expect

In Quartus Prime 25.1 Standard (build 1129); the figures vary slightly from build to build:

| | |
|---|---|
| Result | 0 errors |
| Logic | about 1,250 of 32,070 ALMs |
| Memory | 47 M10K blocks (325,696 bits) |
| DSP | 3 blocks |
| Fmax | about 115 MHz (slow corner, 85 °C); timing met at 50 MHz |

The generated CPU is byte-identical to what Quartus 18.1 generates for the same settings; see
[`../../verification/`](../../verification/README.md).
