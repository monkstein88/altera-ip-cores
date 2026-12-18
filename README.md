# altera-ip-cores

IP components for Intel/Altera **Quartus Prime** and **Platform Designer (Qsys)**.

Four of them are original work. The other two are vendor cores preserved from
Quartus releases that no longer ship them: Intel's SDRAM controller and its
Nios II processor.

All four originals carry documentation, self-checking testbenches and a
Platform Designer component. What differs is how far each has been taken
towards hardware: the two firewalls have been **programmed onto a board**, the
SDRAM controller has been **run on two different boards driving two different
parts**, and the SD card controller has **no board demonstration at all** — the
DE10-Lite these examples target has no microSD socket.

The four original cores are **MIT licensed**; the two vendor cores keep
Intel's own terms — see [Licence](#licence).

---

## What's here

| Component | Catalog name · version · group | What it is | Status |
|---|---|---|---|
| [`altera_avalon_mm_firewall`](altera_avalon_mm_firewall/README.md) | **Avalon-MM Firewall** · v1.0 · *Bridges and Adapters / Custom* | Burst-capable access-control and fault-isolation firewall for Avalon-MM. Default-deny address windows with per-window read/write/burst permission, whole-burst range checking, downstream timeout detection and an explicit software recovery sequence | **Verified on hardware.** 632 checks, 22 assertions, 11 cover points |
| [`altera_axi4_lite_firewall`](altera_axi4_lite_firewall/README.md) | **AXI4-Lite Firewall** · v2.0 · *Bridges and Adapters / Custom* | The same idea on AXI4-Lite: single transactions, capture-and-redrive rather than pass-through | **Verified on hardware.** 103 checks, 14 assertions, 6 cover points |
| [`altera_avalon_mm_sdram_controller`](altera_avalon_mm_sdram_controller/README.md) | **Avalon-MM SDRAM Controller (per-bank rows)** · v1.0 · *Memory Interfaces and Controllers / Custom* | SDR SDRAM controller that keeps one open row *per bank* and treats a read/write turnaround as the datasheet does, rather than as a full row cycle. Drop-in replacement for the vendor core below | **Run on two boards — 8/8 RTL scenarios and 10/10 Nios II checks pass on a Terasic DE0-Nano and on a DE10-Lite, including refresh retention.** 199.8 MB/s on row hits, 99.9% of the bus. 3.6–8.9× the vendor core on mixed and scattered traffic, for 3.8× the logic. 3,075 testbench checks across 19 configurations, four board demonstrations on two parts, 295 documentation claims checked |
| [`altera_avalon_mm_sdcard_controller`](altera_avalon_mm_sdcard_controller/README.md) | **Avalon-MM SD Card Controller (SPI)** · v1.0 · *Memory Interfaces and Controllers / Custom* | SD card controller in SPI mode. Hardware does the link layer — framing, CRC7/CRC16, tokens, multi-block streaming, pre-emptive busy polling, optional DMA — and a Nios II HAL driver does the card protocol, including card changes and, with the DMA, transfers it does not wait for; a FatFs disk I/O layer ships beside it | **Never on a board.** 104 checks with the full-core suite run in 5 configurations, 28 assertions, 6 cover points, the HAL driver itself run against the RTL in 4 builds, 22 checks on the Platform Designer component, 325 documentation claims and 9 generated figures checked. Synthesised, fitted and timed for the DE10-Lite part in Quartus 18.1: **115.9 MHz**, 1769 logic cells, one M9K. **98.1% of SPI line rate**, measured |
| [`altera_avalon_new_sdram_controller`](altera_avalon_new_sdram_controller/README.md) | **SDRAM Controller Intel FPGA IP** · v20.1 · *Memory Interfaces and Controllers / SDRAM* | Intel's own SDRAM controller, kept here because current Quartus releases no longer ship it | Vendor IP, unhidden so it is usable — see *Provenance*. **Demo verified on hardware:** all 64 MB written and read back at 194 MB/s |
| [`altera_nios2_gen2_cpu`](altera_nios2_gen2_cpu/README.md) | **Nios II Processor** · v18.1 · *Embedded Processors* | Intel's Nios II gen2 processor from Quartus 18.1, with the encrypted generator that writes its RTL and the `eperlcmd` that runs it, kept here because current Quartus releases no longer ship them. Linux and Windows | Vendor IP — see *Provenance*. Its generator writes the same RTL as 18.1's own in 236 of 236 runs, and its test system generates and compiles in Quartus 25.1 Standard and **runs on a DE0-Nano** |

The two firewalls appear in the IP Catalog under **Bridges and Adapters /
Custom**; the two SDRAM controllers and the SD card controller under **Memory
Interfaces and Controllers** — the SDRAM and SD cores in *Custom*, Intel's in
*SDRAM*; and the Nios II processor under **Embedded Processors**.

### Verified on hardware means verified on hardware

Every demonstration here except the SD card controller's was built, programmed
and run on physical hardware, and each reports its own pass/fail over JTAG
rather than asking you to read LEDs. Most target a DE10-Lite (Intel MAX 10,
`10M50DAF484C7G`); the SDRAM controller additionally targets a DE0-Nano
(Cyclone IV E, `EP4CE22F17C6`), because a second part is the only way to tell a
controller that is correct from one that is fitted to a single geometry:

| | Avalon-MM Firewall | AXI4-Lite Firewall | Avalon-MM SDRAM Controller | SDRAM Controller Intel FPGA IP |
|---|---|---|---|---|
| RTL demo — no CPU, no software | 16/16 scenarios at 50 MHz | 16/16 scenarios at 50 MHz | **8/8 on the DE10-Lite and 8/8 on the DE0-Nano**, both at 100 MHz | 8/8 scenarios at **100 MHz** |
| Nios II/f demo — C, in a generated Qsys system | 41/41 checks at **100 MHz** | 33/33 checks at 100 MHz | **10/10 on each board**, at 100 MHz | — |

**Two cores are absent from that table.**

`altera_avalon_mm_sdcard_controller` has no board demonstration at all. The
DE10-Lite has no microSD socket, so one would need a breakout on the 2x20 GPIO
or Arduino header and its own pinout. What it does have is 104 self-checking
assertions against a card model written to the SD specification — including every
failure a card can report — run across five configurations, bound SVA assertions
proven live by fault injection, its HAL driver run against the RTL rather than
only compiled, 22 checks on its Platform Designer component, and a measured 98.1%
of SPI line rate. It also synthesises, fits and meets a 100 MHz clock on the
DE10-Lite's own part at 1769 logic cells and one M9K, and its component is loaded
into real Platform Designer rather than only against stubs — so what is missing
is a socket and a card, not a build.

Its user guide and block-diagram document are
built from that same simulation — every timing figure in them is cut out of a
recorded VCD rather than drawn, so a figure cannot outlive the RTL it describes.
All of it in simulation.

`altera_nios2_gen2_cpu` is the other, for a different reason: the processor is
what the Nios II demos run on rather than what they test, and they ran on
Quartus 18.1's own copy of it, not this one. Its own test system, for the
DE0-Nano, was generated and compiled in Quartus 25.1 Standard on Windows and
run on the board: a program downloaded through the JTAG debug module prints its
checks over the JTAG UART and counts on the LEDs.

The Avalon firewall's demos are the source of its published resource and Fmax
numbers: 60.77 MHz with the combinational rule lookup, 95.85 MHz with
`REGISTER_LOOKUP` enabled, at the core's default parameters on a `C7` part.

**Intel's** SDRAM demo writes and verifies **all 33,554,432 words** of the
DE10-Lite's 64 MB chip and times the transfer: **194 MB/s sequential**, 97% of
the 200 MB/s theoretical peak for a 16-bit bus at 100 MHz, against 22 MB/s when
every access is forced to miss its row. The replacement core is measured on the
same board against the same stimulus and reaches **199.8 MB/s** on row hits —
and 3.6–8.9× Intel's core once the access pattern stops being purely
sequential, which is the whole reason it exists.

The two boards do not carry the same part: the DE0-Nano's IS42S16160B has 9
column bits and 32 MByte, the DE10-Lite's IS42S16320D has 10 and 64. The
address decode, the preset mechanism and every derived timing are therefore
exercised across two geometries rather than fitted to one.

---

## Adding the cores to Platform Designer

1. Clone this repository.
2. In Quartus, open **Platform Designer (Qsys)**.
3. Go to **Tools ▸ Options ▸ IP Search Path**.
4. Click **Add…** and select the **top level of your clone** — the
   `altera-ip-cores` directory itself.
5. **File ▸ Refresh System.** All six cores appear in the IP Catalog — the
   two firewalls under *Bridges and Adapters / Custom*, the per-bank SDRAM
   controller and the SD card controller under *Memory Interfaces and
   Controllers / Custom*, Intel's SDRAM controller under *Memory Interfaces and
   Controllers / SDRAM*, and the Nios II processor under *Embedded Processors*.

> Intel shipped the SDRAM controller with `HIDE_FROM_QUARTUS` and
> `HIDE_FROM_SOPC` set, which kept it out of the catalog. Both are `false`
> here, so it now appears as **SDRAM Controller Intel FPGA IP** under *Memory
> Interfaces and Controllers / SDRAM* — confirmed in Platform Designer, with
> the component resolved from this repository. See *Provenance*.
>
> If your Quartus still ships its own copy, the catalog offers **both
> versions** — right-click gives *Add version 20.1…* (this repository)
> alongside your installation's. 18.1 Standard, for instance, still carries a
> live copy under `ip/altera/sopc_builder_ip/`, so both appear. Check which
> version you are adding.
>
> By 25.1 Standard the IP is genuinely gone: it survives only as an entry in
> `quartus/common/misc/outdated_ip/`, with no `_hw.tcl` anywhere in the
> installation. That is the gap this copy fills. Unlike the firewalls'
> examples, this core is not MAX 10 specific — it instantiates for any family
> your Quartus supports.

> The Nios II processor is found through the `nios2_legacy.ipx` index in its
> directory. Quartus 18.1 still ships its own copy, so there the catalog lists
> *Nios II Processor* 18.1 twice; both generate the same CPU. 25.1 Standard
> ships none — `ip/altera/nios2_ip/` is empty and `eperlcmd` is gone — and that
> is the gap this copy fills. It runs Intel's encrypted generator on the 18.1
> `eperlcmd` it carries, for Linux and for Windows. See
> [its README](altera_nios2_gen2_cpu/README.md).

### To open a Nios II example's system in the GUI, add two more paths

Each firewall's protected peripheral is consumed two different ways, and only
one of them goes through the IP catalog:

| Example | How it gets the demo peripheral | Needs a search path? |
|---|---|---|
| `de10_lite_rtl` | plain RTL — the `.qsf` lists `../../common/demo_*.sv` | **no** |
| `de10_lite_nios` | a Qsys component — `add_instance tgt demo_*` | **yes** |

So the RTL demos build and simulate from a clone with no IP settings at all.
Only the Nios II systems resolve the peripheral through Platform Designer, and
only they need:

```
<clone>/altera_avalon_mm_firewall/example/common
<clone>/altera_axi4_lite_firewall/example/common
```

**Why the top-level path is not enough:** Platform Designer does not scan a
search-path directory to unlimited depth. Each core's `_hw.tcl` sits one level
below the top of the clone and is found; the demo peripherals sit three levels
below it, in `<core>/example/common/`, and are not. Nothing about the
components themselves is different — both declare the same *Bridges and
Adapters / Custom* group as the firewalls beside them, and neither is hidden.
It is purely how far the scan reaches.

Without those paths the catalog looks correct — the firewalls are there — and
opening a Nios II system fails to resolve `demo_avl_mm_target_slave` or
`demo_axi4_lite_target_slave`.

> This affects the **GUI only**. Each Nios II example's `build.sh` passes the
> paths it needs to `qsys-script` directly, so building one from the command
> line works without touching your global IP settings. The RTL demos have no
> `build.sh` — they are ordinary Quartus projects, compiled with
> `quartus_sh --flow compile`.

### Nios II software

**Both firewalls and the SD card controller** ship a Nios II HAL driver and a `*_sw.tcl`, so
`nios2-bsp-generate-files` finds the driver on the same IP search path and
compiles it into your BSP automatically. Adding the component to the system is
the whole integration step — there is nothing to copy by hand.

| Core | Driver | BSP description |
|---|---|---|
| `altera_avalon_mm_firewall` | `HAL/src/altera_avalon_mm_firewall.c` | `avl_mm_firewall_sw.tcl` |
| `altera_axi4_lite_firewall` | `HAL/src/altera_axi4_lite_firewall.c` | `axi4_lite_firewall_sw.tcl` |
| `altera_avalon_mm_sdcard_controller` | `HAL/src/altera_avalon_mm_sdcard_controller.c` | `altera_avalon_mm_sdcard_controller_sw.tcl` |

All three set `auto_initialize`, so the BSP constructs every instance in
`alt_sys_init.c` and runs it before `main()`: base address and interrupt from
`system.h`, a version check against `CORE_INFO`, and the ISR registered. What
that deliberately does *not* do is the part that depends on your system rather
than on the hardware:

- **The firewalls** do not program the rule table or install the
  peripheral-reset callbacks — neither can be derived from the hardware. That
  division is the safe one: the table resets empty and the hardware is
  default-deny, so the state after `alt_sys_init()` is *everything denied*.
- **The SD card controller** does not identify the card, which takes hundreds of
  milliseconds and may find an empty socket. The first block read or write does
  it instead, and the driver notices a card being removed or swapped.

The SD card controller also ships a FatFs disk I/O layer,
[`software/fatfs/diskio_altera_sdcard.c`](altera_avalon_mm_sdcard_controller/software/fatfs/diskio_altera_sdcard.c).
The BSP deliberately does not build it — it needs FatFs's headers, which a system
without FatFs does not have — so an application that wants a filesystem adds it
to its own build, next to FatFs.

---

## Tool requirements

Everything here except the Nios II processor's own test system was built and
hardware-verified with **Quartus Prime 18.1 Standard**, and programmed with
**25.1 Standard**, whose JTAG server reads the DE10-Lite's chain more reliably.
Their scripts default to exactly that split. The processor's test system,
[`altera_nios2_gen2_cpu/example/de0_nano_nios`](altera_nios2_gen2_cpu/example/de0_nano_nios/README.md),
was built and run with 25.1 Standard alone.

Two separate constraints decide what else will work:

**MAX 10** — needed by both examples, and a **Standard / Lite** feature. It is
*not* dropped in current releases: 18.1 Standard and 25.1 Standard both list it
among their 14 device families. Quartus Prime **Pro** does not support MAX 10
at all, in any version.

**The Nios II processor** — needed only by the `de10_lite_nios` examples, and
discontinued. Intel's guidance is that Nios II software development continues
in **Standard 23.1 or earlier** (Pro dropped it after 23.4, and Pro 24.1
removed the Nios II software binaries entirely). Consistent with that,
`altera_nios2_gen2` resolves under 18.1 here, and 25.1 Standard does **not**
ship it: without [`altera_nios2_gen2_cpu/`](altera_nios2_gen2_cpu/README.md) on
the search path, `build.sh` fails there with *"No module type named
altera_nios2_gen2"*. Adding this repository's top level, as above, puts it on
the path — `build.sh` passes your global search path on with its own — and 25.1
then resolves the processor from this repository. None of these Nios II
examples has been built that way; only the processor's own test system has.

| | MAX 10 | RTL demos | Nios II examples |
|---|---|---|---|
| Quartus Prime 18.1 Standard | yes | **verified on hardware** | **verified on hardware** |
| Quartus Prime 25.1 Standard | yes | **verified on hardware** | not tested — needs `altera_nios2_gen2_cpu/` on the search path |
| Quartus Prime 26.1 Pro | no | no | no |

So the **RTL** demos work on current Standard releases: the Avalon one was
compiled with 25.1 Standard and its bitstream programmed and swept on the
board, all 16 scenarios passing. The **Nios II** examples in the table need
Standard 23.1 or earlier, or — untested for them — 25.1 with
`altera_nios2_gen2_cpu/`; 18.1 is what this repository uses and verifies for
them.

The cores' own RTL is plain synthesisable SystemVerilog with no device
primitives and no vendor attributes, so it is not tied to a family. Only the
examples are.

Two qualifications, both learned the hard way. The SD card controller **does**
infer one memory block — a 1024-byte buffer, 8192 bits — and that is deliberate:
written to read combinationally instead, the same buffer cost 10 118 cells and
87% of the core. Inference is portable in a way a primitive or an attribute
is not, so the family claim survives, but "no inferred memory" was a property
worth giving up.

And "not tied to a release" is a claim to make only after checking. That same
core would not compile in **any** Quartus version until recently, because six of
its modules imported a package in the module header — legal SystemVerilog that
Quartus implements nowhere, accepted without complaint by both simulators here.
It is checked now, by `altera_avalon_mm_sdcard_controller/verification/check_synthesis.sh`
in Quartus 18.1 — the release the hardware examples are built with — against the
real toolchain rather than assumed.

For simulation, all four original cores have an open-source **Verilator**
regression — 5.050 or newer, because older releases do not implement the SVA the
assertions use. What differs is what else each one has been run under:

| Core | Verilator | Questa/ModelSim | Icarus |
|---|---|---|---|
| `altera_avalon_mm_firewall` | yes | yes — coverage, assertions | yes — functional only, `-DICARUS` skips the SVA bind |
| `altera_axi4_lite_firewall` | yes | yes — coverage, assertions | yes — same |
| `altera_avalon_mm_sdram_controller` | yes — 19 configurations, plus Quartus Analysis & Synthesis | yes — 15 of those, coverage, assertion non-vacuity | — |
| `altera_avalon_mm_sdcard_controller` | yes — 3 testbenches, the full-core one in 5 configurations, with assertions, and the HAL driver compiled and run against the RTL in 4 builds, plus Quartus synthesis, fit and timing and a real Platform Designer generate | yes — 7 runs, coverage, assertion non-vacuity, cover directives | — |

The SD card controller additionally carries three checks that need no simulator
at all: `verification/check_hw_tcl.tcl` executes its Platform Designer component
against stubbed Qsys commands, `verification/check_driver_builds.sh` compiles
the HAL driver and its FatFs glue against stubbed headers under `-Wall -Wextra`
and unit-tests its CSD capacity arithmetic, and `verification/check_figures.sh`
re-renders every figure in its documentation and compares it byte for byte
against the tracked copy. All three catch the dull mechanical faults — a renamed
parameter, a port added to an interface that does not exist, a typo in the
driver, a diagram left behind by the RTL it describes — that otherwise survive
until someone with the full toolchain tries to build a project.

That last clause turned out to be the point. Nobody had tried, and the core's RTL
did not compile in Quartus at all. So it now also carries two checks that use the
real toolchain rather than deferring to it: `verification/check_synthesis.sh`
synthesises, fits and times it for the DE10-Lite part and holds area and Fmax to
a budget, and `verification/check_qsys.sh` loads the component into real Platform
Designer and generates a system from it. A stub agrees with whatever the script
tells it; these two do not.

It also carries `verification/check_assertions_fire.sh`, which injects faults
into scratch copies of the RTL and requires each to be caught by the assertion
meant to catch it. An assertion whose antecedent is never true passes exactly as
convincingly as one doing real work, and the only way to tell them apart is to
break the design on purpose. That check earned its place on the first run, by
rejecting a fault that turned out to be unreachable.

The Intel SDRAM core's example carries a Questa testbench that runs against
Intel's functional memory model, generated on demand from your own Quartus
installation. Each core's README documents its flows and what each one does and
does not cover.

---

## Layout

```
altera-ip-cores/
├── tools/                              repository-wide checks: this README
│                                       against the tree, and every core's own
│                                       fact checker run from one place
├── altera_avalon_mm_firewall/          Avalon-MM Firewall: rtl, tb, doc,
│   ├── HAL/ inc/ *_sw.tcl             HAL driver the BSP picks up itself,
│   ├── example/de10_lite_rtl/         and two hardware demos
│   └── example/de10_lite_nios/
├── altera_axi4_lite_firewall/          AXI4-Lite Firewall, same shape
│   ├── HAL/ inc/ *_sw.tcl
│   ├── example/de10_lite_rtl/
│   └── example/de10_lite_nios/
├── altera_avalon_mm_sdram_controller/  SDRAM controller, per-bank open rows
│   ├── rtl/ tb/ simulation/ doc/       and the same shape as the firewalls
│   ├── benchmark/                      the ruler it and Intel's are measured on
│   ├── example/de10_lite_rtl/          four board demos, all run on silicon:
│   ├── example/de10_lite_nios/         two boards x (RTL sequencer, Nios II),
│   ├── example/de0_nano_rtl/           on two parts of different geometry
│   └── example/de0_nano_nios/
├── altera_avalon_mm_sdcard_controller/ SD card controller, SPI mode
│   ├── rtl/ tb/ simulation/            card model, three testbenches, bound SVA,
│   │                                   and the HAL driver run against the RTL
│   ├── doc/                            user guide, block diagrams, generated
│   │                                   figures — the timing ones cut from a VCD
│   ├── HAL/ inc/ *_sw.tcl              HAL driver the BSP picks up itself
│   ├── software/fatfs/                 FatFs disk I/O layer, not built by the BSP
│   └── verification/                   hw.tcl, driver, assertion and wave checks,
│                                        plus Quartus synthesis and a real
│                                        Platform Designer generate
├── altera_avalon_new_sdram_controller/ Intel's SDRAM controller, unhidden
│   └── example/de10_lite_rtl/          plus one hardware demo
└── altera_nios2_gen2_cpu/              Intel's Nios II processor from 18.1,
    ├── altera_nios2_gen2/ tools/       with the generator that writes its RTL
    ├── verification/                   that generator against 18.1's own
    ├── example/de0_nano_nios/          a test system, run on the board
    └── doc/                            how its RTL is generated, what changed
```

Each core's own `README.md` is the real documentation: design rationale,
register map, parameters, verification status and known limitations. All four
original cores additionally carry a full user guide and an architecture or
block-diagram document, in Markdown and PDF, under `doc/` — each with a
`check_facts.py` that re-derives every number in them from the RTL and fails if
any has drifted.

Those scripts check their own core and nothing above it. This file used to be
the one document in the repository that no tool policed, which is exactly how it
came to describe the SDRAM controller as never having reached a board two
paragraphs after a table saying it had — and, later, to credit the SD card
controller with 19 assertions and 6 cover points against a file holding 24 and 5.

It is policed now:

```bash
python3 tools/check_readme.py     # this file, against the tree
./tools/check_all.sh              # the above, every core's check_facts.py,
                                  # and the SD card controller's full check
```

`tools/check_readme.py` re-derives what is mechanically derivable — every
relative link and the heading each anchor points at, every core directory and
component file, the directories the layout tree names, the assertion and
cover-point counts in the status cells, the presence of the user guide and
block-diagram document each core is claimed to have, and whether a Questa cell
claims a flow was run against a file saying it was not. It does **not**
re-measure anything: throughput, F_max and board pass counts came from hardware
and from simulations whose logs are not tracked, and a checker that pretended to
verify them would be theatre. Where this file repeats a figure a core's own
README also quotes — the SD card controller's check count, documentation-claim
count, logic cells and F_max — it checks that the two agree, and that core's
`check_facts.py` holds its README to the source.

Writing it immediately paid for itself twice — once on a pair of links that no
longer resolved, and once on its own first draft, where the row lookup matched a
different table keyed by the same core names, hit a length guard, and skipped
every check below it while reporting green.

---

## Provenance

**`altera_avalon_mm_firewall`, `altera_axi4_lite_firewall`,
`altera_avalon_mm_sdram_controller` and `altera_avalon_mm_sdcard_controller`
are original work.** There is no stock
Avalon-MM or AXI firewall in the Intel FPGA IP catalog; both firewalls were
written from scratch, and each core's README explains the reasoning behind its
design decisions.

The SDRAM controller is also written from scratch. It is a *replacement* for
the vendor core in the next directory, not a derivative of it: it shares that
core's slave port, conduit and default address map so it can be substituted
without disturbing a system, and shares none of its RTL. Intel's controller is
generated on demand for the benchmark to measure against, and that generated
output is never committed — see
[`altera_avalon_mm_sdram_controller/benchmark/README.md`](altera_avalon_mm_sdram_controller/benchmark/README.md).

**`altera_avalon_new_sdram_controller` is Intel's own IP**, copyright
© 2001–2020 Intel Corporation, and is licensed separately — see *Licence*
below. It was obtained via the Trenz Electronic forum.

It is preserved here because Quartus stopped shipping it. What was checked:
18.1 Standard still carries a live copy under `ip/altera/sopc_builder_ip/`,
while 25.1 Standard has **no copy at any depth** — only an entry in
`quartus/common/misc/outdated_ip/` marking it retired. The component itself is
version 20.1, which is the last version this repository's copy came from.

**Two properties are changed from Intel's original**, and the change is marked
as such in the file. `HIDE_FROM_SOPC` and `HIDE_FROM_QUARTUS` were `true`,
which is what kept the component out of the Platform Designer catalog: Intel
was retiring it from the catalog in 20.1, so it stayed instantiable for
existing designs but was hidden from new ones. Both are `false` here, because a
core you cannot find is not a core you can use. Nothing else in the `_hw.tcl`,
and nothing in the Perl generators or the generated RTL, is altered — the
component still produces the same 722-line controller with the same SDRAM pin
set.

**`altera_nios2_gen2_cpu` is Intel's own IP as well**: the Nios II gen2
processor, version 18.1, copyright Altera Corporation / Intel Corporation, with
the parts of Quartus Prime 18.1 Standard that generate its RTL — the encrypted
generator, the Europa Perl libraries it uses, and `eperlcmd`, the Perl 5.8.9
with decryption built in that runs it, for Linux and for Windows. It was copied
from installed copies of 18.1 Standard, and is licensed separately — see
*Licence* below.

It is preserved for the same reason as the SDRAM controller: 18.1 Standard
ships it, and 25.1 Standard does not — `ip/altera/nios2_ip/` is empty and
`eperlcmd` is gone, so nothing in that release can generate the processor.

**Eight of its 500 files differ from 18.1's**, all listed in its
[`NOTICE`](altera_nios2_gen2_cpu/NOTICE). `altera_nios2_unit_hw.tcl` looks for
the core's files beside itself rather than in the Quartus installation, and
runs the bundled `eperlcmd` for the system it is on; five Perl library files
carry small edits that do not change what is generated; and a starter script
and the `.ipx` index are new. The generator itself is Intel's original encrypted file, and it writes the
same RTL as 18.1's own in all 236 runs its `verification/` checks.

### Licence

Four of the six directories are **MIT licensed** — free to use, modify and
redistribute, including commercially, provided the copyright notice travels
with them. See [`LICENSE`](LICENSE).

| Directory | Licence |
|---|---|
| `altera_avalon_mm_firewall/` | MIT — RTL, testbenches, documentation, HAL driver, DE10-Lite examples |
| `altera_axi4_lite_firewall/` | MIT — same |
| `altera_avalon_mm_sdram_controller/` | MIT — RTL, Platform Designer component, benchmark harness, documentation |
| `altera_avalon_mm_sdcard_controller/` | MIT — RTL, testbenches and card model, Platform Designer component, HAL driver, FatFs disk I/O layer, documentation. FatFs itself is not included |
| `altera_avalon_new_sdram_controller/` | **Intel's own terms, not MIT** — except its `example/`, `NOTICE` and `README.md`; see below |
| `altera_nios2_gen2_cpu/` | **Intel's own terms, not MIT** — except its `verification/` scripts, `example/`, `doc/`, `tools/linux64/eperl.sh`, `.gitattributes`, `NOTICE` and `README.md`; see below |

`altera_avalon_new_sdram_controller/` is one of two exceptions. Intel's controller
in it is **excluded from that licence** and is not the author's to relicense.
It stays under Intel's own terms — the Intel
Program License Subscription Agreement / Intel FPGA IP License Agreement
referenced in its file headers, which in substance restrict use to programming
devices manufactured and sold by Intel/Altera or their authorised distributors.
See [`altera_avalon_new_sdram_controller/NOTICE`](altera_avalon_new_sdram_controller/NOTICE),
which also records the modification made to it here. Three things in that
directory are the author's own and are MIT, as `LICENSE` and the NOTICE both
record: its DE10-Lite `example/`, which instantiates Intel's controller without
containing it, the `NOTICE` and the `README.md`.

`altera_nios2_gen2_cpu/` is the other, on the same terms: Intel's Nios II
processor and the 18.1 tools that generate it are **excluded from that
licence**. Its `tools/linux64/` also carries two open-source parts that Intel
ships with Quartus, OpenSSL's `libcrypto` and the standard libraries of Perl
5.8.9, each under its own licence, and its `tools/win64/` carries OpenSSL again
and Microsoft's Visual C++ 2013 runtime, each under its owner's terms. See
[`altera_nios2_gen2_cpu/NOTICE`](altera_nios2_gen2_cpu/NOTICE), which lists
every change made to it here. The author's own work in that directory is MIT:
the `verification/` scripts, the test system in `example/`, which instantiates
the processor without containing it, `doc/` apart from the code it quotes, the
starter script `tools/linux64/eperl.sh`, the `.gitattributes`, the `NOTICE` and
the `README.md`.

If you take everything except `altera_avalon_new_sdram_controller/` and
`altera_nios2_gen2_cpu/`, only the MIT licence applies.

One caveat for `altera_avalon_mm_sdram_controller`: its benchmark can *generate* Intel's
controller and memory model from your own Quartus installation, to measure
against. That generated output is Intel's, under Intel's terms, and is
gitignored rather than committed. Nothing Intel-derived ships in this
repository outside `altera_avalon_new_sdram_controller/` and
`altera_nios2_gen2_cpu/`.
