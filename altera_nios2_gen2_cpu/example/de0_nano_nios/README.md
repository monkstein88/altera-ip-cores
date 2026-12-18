# Nios II/f test system (DE0-Nano)

A small [Platform Designer](qsys/build_system.tcl) system around the Nios II core in this component, for
Terasic's **DE0-Nano** (Intel Cyclone IV E, `EP4CE22F17C6`), and a program that shows the processor
running on the board.

| In the system | |
|---|---|
| Clock | the board's 50 MHz oscillator, used directly |
| Processor | Nios II/**f**, with its default caches, multiplier and JTAG debug module |
| Memory | 32 KB of on-chip RAM, for code and data |
| Peripherals | JTAG UART, system ID, a 1 ms timer, and an 8-bit output for the LEDs |

It answers two questions: **does the core still generate and compile in a Quartus that no longer ships
it, and does the result run?**

## Building it

```bash
./build.sh          # the hardware: Platform Designer system, then the Quartus compile
./build.sh sw       # the BSP and the program in software/main.c
./build.sh run      # load the FPGA, download the program, show its output
./build.sh clean    # remove build output
```

- **Quartus.** The script uses the Quartus that `QUARTUS_ROOTDIR` names, and the Nios II software tools
  that `SOPC_KIT_NIOS2` names when it is set. It was written for, and tested with, Quartus 25.1
  Standard. With 18.1 Standard only the Platform Designer generation of this system was tried; the
  compile, software and run steps were not.
- **Licence.** The Nios II/f needs a licence in the Quartus you use. Without one, Quartus writes
  `de0_nano_nios_time_limited.sof` instead of `de0_nano_nios.sof`, and `./build.sh run` does not load it.
- **Linux:** run it from any shell.
- **Windows:** run it from **Git Bash**. The `sw` step is the exception: the BSP's makefiles need a
  `make` that understands Windows drive paths, which Git Bash does not have. It was run in a Cygwin
  shell with `make`, the Nios II tools on `PATH`, and conversion of Cygwin paths to Windows ones for
  the BSP tools; the other steps work in such a shell as well.
- **WSL with a Windows Quartus does not work**, for any step: WSL is Linux, and a Windows Quartus has
  no Linux programs. That rules out the Nios II Command Shell as Quartus 25.1 installs it, which runs
  in WSL, and `bash` typed in PowerShell or cmd, which is usually WSL too. The script stops with a
  message there.
- The script finds the CPU through the component's `nios2_legacy.ipx`, whatever your global IP search
  path says. If your search path also contains the component, Platform Designer lists it twice; the
  script's own path comes first.
- `qsys/nios_sys.qsys` is the saved system, so it also opens in the Platform Designer GUI.
  `qsys/build_system.tcl` builds it from scratch.

## What to expect from the build

In Quartus Prime 25.1 Standard (build 1129) on Windows; the figures vary from build to build:

| | |
|---|---|
| Result | 0 errors |
| Logic | about 3,300 of 22,320 logic elements |
| Memory | 47 of 66 M9K blocks (325,696 bits) |
| Multipliers | 6 of 132 embedded 9-bit elements |
| Fmax | 84 to 95 MHz over four builds (slow corner, 85 °C); timing met at 50 MHz |

The program is about 15 KB, which leaves 16 KB of the on-chip RAM for stack and heap.

## On the board

`./build.sh run` loads the bitstream into the FPGA's RAM over JTAG. It stays until the board is powered
off; the board's configuration flash is not written. It then downloads the program through the
processor's JTAG debug module and prints what the program writes to the JTAG UART:

```
Nios II on the DE0-Nano: hello
sysid 0x12345678 ok
mul 3197704712 div 123456 rem 789
ram check: 0 bad words, sum 0x5e949e00
timer: 193 ticks in 200 ms at 1000 ticks/s
counting on the LEDs
led 0
led 32
```

The eight LEDs then count in binary, about ten steps a second. **KEY0** is the system's reset.

The tick count on the `timer` line is a little under 200 because the delay it measures is a calibrated
loop, not a timer. What the line shows is that timer interrupts arrive.

## What is here

| Path | What it is |
|---|---|
| `build.sh` | the four steps above |
| `qsys/` | the system: `build_system.tcl` and its saved result, `nios_sys.qsys` |
| `rtl/de0_nano_nios_top.sv` | connects the system to the board's clock, KEY0 and LEDs |
| `quartus/` | the project, with pin assignments from Terasic's `DE0_Nano_GOLDEN_TOP`, and timing constraints |
| `software/main.c` | the board-check program |

## Test status

Built and run on Windows with Quartus 25.1 Standard, on a DE0-Nano. **Not built on Linux.**
