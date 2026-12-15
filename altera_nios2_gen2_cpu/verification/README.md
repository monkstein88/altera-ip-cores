# Verification: does this core still generate Quartus 18.1's RTL?

This folder runs the generator in this core, the way `altera_nios2_unit_hw.tcl` runs it in Platform
Designer (`tools/linux64/eperl.sh` with the encrypted `altera_nios2_gen2/generate_rtl.epl`), and compares
its output with Quartus 18.1's own Nios II core, run by 18.1's own `eperlcmd`.

It covers **59 processor configurations in 4 modes, 236 runs**: Verilog and VHDL, for synthesis and for
simulation. Twelve configurations were captured from Platform Designer 25.1; the other 47 are derived from
them. On six of them (`f_nocache`, `x_3pdbg`, `x_fa`, `x_hp`, `x_small_div`, and `x_pm` in VHDL) 18.1's
own generator stops with an error; this core must stop with the same error.

**Result:** all 236 runs are identical to 18.1: generated files, exit codes and log messages.

## Running it

```bash
./matrix.sh reference            # 236 runs with Quartus 18.1's own core   -> out/reference
./matrix.sh core                 # 236 runs with this core, compared run by run with out/reference
```

Without Quartus 18.1, compare with the stored checksums instead:

```bash
./matrix.sh core                 # no out/reference: it only runs
./check_golden.sh core           # every generated file and exit code against golden.sha256
```

- **What you need:** Linux, and Quartus 18.1 and/or 25.1 Standard. They are expected at
  `/opt/intelFPGA/18.1/quartus` and `/opt/altera/25.1std/quartus`; set `Q18` and `Q25` if yours are elsewhere.
  Each matrix takes about 2 minutes on a 20-thread desktop. `JOBS` sets how many runs go in parallel
  (default 8).
- **The licence.** As in Platform Designer, the generator asks Quartus for a Nios II licence and writes
  plain-text RTL only when it finds one; otherwise the RTL is encrypted or evaluation (time-limited) RTL,
  and the comparison means nothing. `matrix.sh` warns when that happens.
- **Output** goes to `out/` (about 170 MB per matrix), which git ignores.
- `golden.sha256` holds the checksums of the 4,200 generated files and exit codes of the 18.1 reference.
  The reference itself is not stored here, because it is Intel's generated RTL.
  To check a rebuilt one, run `./check_golden.sh reference`.

## What is here

| Path | What it is |
|---|---|
| `matrix.sh` | all configurations and modes, for this core or for the 18.1 reference, and the comparison |
| `check_golden.sh`, `golden.sha256` | the comparison with the stored checksums |
| `gen.sh` | one generator run: which core, which configuration, which mode |
| `configs/` | the 12 configurations captured from Platform Designer |
| `configs_x/`, `derive_configs.pl`, `variants_x.txt` | the 47 derived ones and how they were derived |
| `systems/`, `variants.txt`, `make_variant.sh`, `capture.sh` | the small Platform Designer systems the first 12 came from, and the scripts that build and capture them |
