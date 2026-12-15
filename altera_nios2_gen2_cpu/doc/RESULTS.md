# RESULTS — Nios II gen2 (/f) from Quartus 18.1 Std running in Quartus 25.1 Std

> **Paths:** in this folder, `ip/nios2_legacy/` is the core folder (`../`), and the test project is
> [`../example/de1_soc_nios/`](../example/de1_soc_nios/README.md) (`test/run_all.sh` became its `build.sh`).

**Outcome: it works.** I ran it headless on Linux, with nothing under /opt changed.

| Step (Quartus 25.1std.0 b1129) | Result |
|---|---|
| `ip-catalog` lists `altera_nios2_gen2` + `altera_nios2_gen2_unit` from the library | ✅ |
| `qsys-script` builds the test system (clk, Nios II **Fast**, 32 KB on-chip RAM, JTAG UART, sysid; reset @0x10000, exception @0x10020) | ✅ no validation errors |
| `qsys-generate --synthesis=VERILOG` (Generate HDL) | ✅ 0 errors. Generator reports "Plaintext license found" → "Creating plain-text RTL" |
| `qsys-generate --simulation=VERILOG` | ✅ 0 errors |
| `quartus_sh --flow compile` (5CSEMA5F31C6) | ✅ 0 errors. 1,249 ALMs, 47 M10K, 3 DSP. Fmax for clk_clk = 111 MHz (slow 85C), +11.0 ns slack @50 MHz |
| License / OpenCore Plus | No OpenCore Plus or license messages. Output is a normal `nios_test.sof` (not `_time_limited`) |

## What 25.1 Std is missing (and how I handled it)
- `ip/altera/nios2_ip/` is an **empty directory** in 25.1, so the Nios II hw.tcl files are gone.
- `quartus/linux64/eperlcmd` is gone. The CPU's RTL generator is an **encrypted** perl script (`generate_rtl.epl`), and only eperlcmd can run it. I bundled the 18.1 binary with its `libcrypto.so.1.0.0` and its perl 5.8.9 std libs. It runs fine on this machine's modern glibc.
- The Europa perl libs still exist in 25.1 but have changed. I bundled the 18.1 versions so the generator sees what it was written for.
- `quartus/common/misc/outdated_ip/altera_nios2_gen2.odip` marks versions [1.0, 23.1] with an **EOL icon only**. It does not block anything, so Platform Designer will just show the IP as end-of-life.
- 25.1 does still ship `ip/altera/altera_nios2_gen2_rtl/` (an encrypted rtl module), the TMR comparator, the bridges, and `nios2eds/`. None of these were needed for this.

## Failures I hit along the way
1. First `qsys-generate`:
   `Error: cpu: Can't find Perl script .../ip/nios2_legacy/generate_rtl.epl used to generate RTL`
   followed by `can't use empty string as operand of "!"`. The cause: when 25.1 loads a hw.tcl through an .ipx, `[info script]` is empty, so the resolved dir was the library root. I fixed it with patch 1 in PATCHES.md.
2. Test-script issues (my script, not the IP): the on-chip RAM interfaces are named `clk1`/`reset1`, and `sync_sysinfo_parameters`/`get_validation_messages` don't exist in qsys-script 25.1 (I used `validate_system`).

## Using it in the Platform Designer GUI
Add `<this dir>/ip/nios2_legacy/nios2_legacy.ipx` (or `.../ip/nios2_legacy/**/*`) to **Tools → Options → IP Search Paths**, or put it in the project's IP search path. "Nios II Processor" then appears under *Embedded Processors*.

## Reproduce
```bash
test/run_all.sh        # catalog check → qsys-script → qsys-generate → project → full compile
```
Logs: `test/qsys-script.log`, `test/qsys-generate.log`, `test/qsys-generate-sim.log`, `test/compile.log`.

## Not tested / caveats
- Linux only. On Windows the patch would also need `eperlcmd.exe` + DLLs and a .bat wrapper.
- Software side: I didn't test BSP/HAL generation with 25.1's `nios2eds` (the `*_sw.tcl` files are in the library), on-board run/JTAG debug, or other Nios variants (/e, MMU, MPU, ECC, TMR, custom instructions).
- Quartus Pro: not attempted (it uses a different, Pro-only IP flow).
- Everything under `ip/nios2_legacy/` is Intel/Altera code copied from 18.1. Keep it private.
