# Nios II Processor (gen2) Intel FPGA IP

Intel's Nios II soft processor, in its Nios II/f and Nios II/e versions, together with the program that
generates its RTL. It is kept here because current Quartus Standard no longer ships it.

**This is not original work.** It is Intel's Nios II gen2 processor from Quartus Prime 18.1 Standard, and it
stays under Intel's terms, not this repository's MIT licence. See [`NOTICE`](NOTICE) for the licence and the
exact list of changes, and the repository [root README](../README.md#licence) for how it sits alongside the
MIT-licensed cores.

| | |
|---|---|
| Component name | `altera_nios2_gen2` (it contains `altera_nios2_gen2_unit`, the CPU itself) |
| Catalog name | **Nios II Processor** |
| Catalog group | Embedded Processors |
| Version | 18.1 |
| Author | Altera Corporation |
| Works in | Quartus Prime **18.1 Standard** and **25.1 Standard**, on **Linux** and **Windows** |

---

## Why it is here

| Quartus | Ships the Nios II processor? |
|---|---|
| 18.1 Standard | **yes**, in `ip/altera/nios2_ip/altera_nios2_gen2/` |
| 25.1 Standard | **no**: `ip/altera/nios2_ip/` is empty, and `eperlcmd`, the program that runs the CPU's generator, is gone |

25.1 does still ship the Nios II software tools (`nios2eds`) and the small bridge components the processor
instantiates. Only the CPU and its generator are missing, and that is the gap this copy fills.

This is the **original generation flow**. 18.1 ships the CPU's RTL generator as an encrypted script,
`generate_rtl.epl`, which only Intel's `eperlcmd` can run (a Perl 5.8.9 with the decryption built in).
Both are here, together with the libraries they need, so Platform Designer 25.1 can run them. `eperlcmd` is
here **for Linux and for Windows**, and the core runs the one for the system it is on.
(A port of the generator to current Perl, which does without `eperlcmd`, exists separately and is not part
of this repository.)

---

## Using it

1. Add the **repository root** to your IP search path (**Tools ▸ Options ▸ IP Search Path**), then
   **File ▸ Refresh System**. The processor appears as *Nios II Processor* under *Embedded Processors*.
   Adding only this folder (`.../altera_nios2_gen2_cpu/**/*`) works too.
2. Or copy this folder into your project as `<project>/ip/<any name>/`. Platform Designer searches a
   project's `ip/` folder by itself.
3. From the command line, the folder's index is enough:
   ```bash
   qsys-generate my_system.qsys --synthesis=VERILOG \
       --search-path="<path>/altera_nios2_gen2_cpu/nios2_legacy.ipx,$"
   ```
   `qsys-generate` treats the folder of the `.qsys` file as the project. If your `.qsys` sits in a subfolder
   such as `hw/`, a copy in `<project>/ip/` is not found by itself: pass it with `--search-path`.

**Keep only one Nios II in view.** If two copies are on the search path, Platform Designer lists two
*Nios II Processor 18.1* components. Quartus 18.1 always has its own, so adding this one there gives you
two; from the command line, the one that comes first on the search path is used. Both generate the same CPU.

**Don't rename or move `altera_nios2_gen2/` or `tools/`.** The core finds its own files by those names,
side by side in the same folder.

When Platform Designer generates the CPU, its log says which copy it used:

```
cpu: nios2_legacy: hw.tcl loaded as '', component dir '<this folder>/altera_nios2_gen2'
cpu:   Generation command is [exec <this folder>/tools/linux64/eperl.sh ... generate_rtl.epl ...]
cpu: # ... Plaintext license found.
```

On Windows the command is `<this folder>/tools/win64/eperlcmd.exe` instead. It also needs Microsoft's
Visual C++ 2015-or-later runtime (`vcruntime140.dll`), which is not bundled: it comes with the Visual C++
Redistributable, and Quartus 25.1 carries a copy in `quartus/bin64`.

As in 18.1, the generator asks Quartus for a Nios II licence. With one it writes plain-text RTL; otherwise
the RTL is encrypted or evaluation (time-limited) RTL.

---

## What was changed

Very little; [`NOTICE`](NOTICE) has the complete list:

- `altera_nios2_unit_hw.tcl` finds the core's files next to itself instead of inside the Quartus installation,
  and runs the bundled `eperlcmd` for the system it is on. [Difference](doc/altera_nios2_unit_hw.tcl.diff).
- Five of the 172 Perl library files have small edits that do not change what the core generates. See
  [doc/EUROPA-EDITS.md](doc/EUROPA-EDITS.md).
- New: the starter script `tools/linux64/eperl.sh` and the index `nios2_legacy.ipx`.

---

## Test status

| What | Linux | Windows |
|---|---|---|
| The generator against Quartus 18.1's own, in 59 processor configurations, Verilog and VHDL, synthesis and simulation: 236 runs. [`verification/`](verification/README.md) | **236 of 236 identical**: generated files, exit codes and log messages | **236 of 236 identical** to 18.1's own Windows generator, in the same three things. The RTL is also the same as on Linux, apart from line endings |
| Platform Designer 25.1 | A Cyclone V test system generates in all four modes with no warnings or errors, and its CPU is identical to 18.1's | The [DE0-Nano example](example/de0_nano_nios/README.md) generates in all four modes with no warnings or errors |
| Platform Designer 18.1 | The same system generates, and its CPU is identical to 18.1's built-in one | The DE0-Nano example generates |
| Compile in Quartus 25.1 | That Cyclone V system compiles with 0 errors | The DE0-Nano example compiles with 0 errors: about 3,300 logic elements, and 84 to 95 MHz over four builds against its 50 MHz clock |
| Nios II software with 25.1's `nios2eds` | not tested | The example's BSP and program build, with the processor's HAL support taken from this component |
| On a board | not tested | The example runs on a DE0-Nano: the program is downloaded through the JTAG debug module, prints over the JTAG UART and drives the LEDs |

**The Linux column was measured before Windows support was added, and has not been re-run since.** That
change adds files Linux does not use and one branch in `altera_nios2_unit_hw.tcl`; on Linux the script
still runs `tools/linux64/eperl.sh`.

**Not tested:** the DE0-Nano example on Linux; Nios II/e, MMU, MPU, ECC and the other options *through
Platform Designer* (the generator itself is checked with all of them); Quartus Pro. On Windows, the
example's software was built in a Cygwin shell; the Nios II Command Shell as Quartus 25.1 installs it
runs in WSL, which the example's script does not support.

---

## What is here

```
altera_nios2_gen2_cpu/
├── README.md              this file
├── NOTICE                 whose it is, the licence, every change
├── .gitattributes         keeps every file here as committed: no line-ending conversion
├── nios2_legacy.ipx       the index Platform Designer reads (any name ending in .ipx works)
├── altera_nios2_gen2/     the component, as in 18.1: hw.tcl files, the encrypted generator,
│                          cpu_lib/, nios_lib/, and the HAL/, UCOSII/ and UCOSIII/ software drivers
├── tools/                 what the generator runs on; must stay next to altera_nios2_gen2/
│   ├── linux64/           eperlcmd, its starter script, OpenSSL, and the Perl 5.8.9 libraries
│   │                      (Windows uses these Perl libraries too)
│   ├── win64/             eperlcmd.exe, with OpenSSL and the Visual C++ 2013 runtime
│   └── sopc_builder_bin/  Intel's Europa Perl libraries: europa/, perl_lib/
├── verification/          the generator against Quartus 18.1: scripts, configurations, checksums
├── example/de0_nano_nios/ a test system for the Terasic DE0-Nano, with build.sh and a test program
└── doc/                   how the generation works, what was changed and why
```

In [`doc/`](doc/):

| Document | What it is |
|---|---|
| [nios2-rtl-generation-study.md](doc/nios2-rtl-generation-study.md) | How Platform Designer generates the CPU, and how its RTL is organised |
| [PATCHES.md](doc/PATCHES.md) | What was taken from 18.1, what was changed and why, on Linux and on Windows |
| [EUROPA-EDITS.md](doc/EUROPA-EDITS.md) | The five edits in the Perl libraries |
| [altera_nios2_unit_hw.tcl.diff](doc/altera_nios2_unit_hw.tcl.diff) | The changed hw.tcl compared with Intel's original |
