# Nios II Gen2 RTL generation — study

> **Paths:** file and line references are to [`../altera_nios2_gen2/`](../altera_nios2_gen2/) in this
> component. The study was made on Linux; on Windows the flow is the same, except that the hw.tcl runs
> `tools/win64/eperlcmd.exe` directly, with no starter script.

Status: complete. Sections 1–3 were written on 2026-12-09; sections 4–6 were finished on 2026-12-10.
Method: I only watched the tools run normally, with strace limited to execve/openat/stat paths, and I read the plaintext files. I didn't decrypt or disassemble anything.

## 1. The sealed script (generate_rtl.epl)
- Size: 38,616 bytes. First 16 bytes: `f0 f8 2e 87 f5 dd 1a 52 60 e5 a1 a3 99 5e 7c 10`.
- Shannon entropy is 7.964 bits/byte, and all 256 byte values occur. There is no plaintext header or marker. This is consistent with whole-file encryption.

## 2. Generation flow
```mermaid
flowchart LR
  PD[Platform Designer / qsys-generate] --> HW[altera_nios2_hw.tcl compose: clock/reset bridges + altera_nios2_gen2_unit]
  HW --> U[altera_nios2_unit_hw.tcl fileset callback sub_quartus_synth / sub_sim_*]
  U -->|writes| CFG[<name>_processor_configuration.pl in Qsys temp dir]
  U -->|exec| W[tools/linux64/eperl.sh] --> EP[eperlcmd -I ... -- generate_rtl.epl]
  EP -->|loads 170 plaintext .pm| G[nios2_gen::create -> nios_gen::gen_cpu_logic -> core make_cpu]
  G -->|writes| OUT[.v .sdc .mif (+ .dat/.hex/.do for sim)]
  OUT --> U2[sub_add_generated_files: add_fileset_file by extension]
```
- **Command line** (from altera_nios2_unit_hw.tcl:~3710 and the execve trace):
  `eperlcmd -I <perl5.8.9 lib> -I <europa> -I <perl_lib> -I <sopc_builder_bin> -I <cpu_lib> -I <nios_lib> -I <component> -I <component> -- generate_rtl.epl --name=nios_sys_cpu_cpu --dir=/tmp/altNNNN.dir/0007_cpu_gen/ --quartus_bindir=/opt/altera/25.1std/quartus/linux64/ --verilog --config=<dir>/nios_sys_cpu_cpu_processor_configuration.pl --do_build_sim=0`. Simulation runs use `--do_build_sim=1 --sim_dir=<dir>`. Pro editions add `--pro_version=1`.
- **Input:** a Perl file whose body is `return { ... };`, i.e. a hash of hashes. hw.tcl writes it in sub_generate_create_processor_config_file (unit_hw.tcl:3594). Its sections:
  - avalon_master_info, custom_inst_info
  - misc_info: core_type, shift_rot_impl, num_shadow_reg_sets, register_file_ram_type, cpuid…
  - ecc_info, mpu_info, mmu_info (TLB size/ways, micro-TLBs)
  - interrupt_info (eic_present, internal_irq_mask), vector_info (reset/exception/break addresses)
  - project_info, debug_info (OCI level: xbrk/dbrk counts, trace)
  - icache_info, fa_info (flash accelerator), dcache_info (size, line size, bursts, victim buffer, ioregion)
  - device_info, multiply_info, divide_info, exception_info
  - brpred_info (branch_prediction_type, bht_ptr_sz)
  - test_info (incl. always_encrypt, performance counters)
- **Outputs**, all written directly by eperlcmd into the `--dir` temp dir (seen in the trace; no other temp files):
  - `<n>.v`: the CPU core plus the OCI modules.
  - `<n>_debug_slave_{sysclk,tck,wrapper}.v`: the JTAG debug bridge.
  - `<n>_mult_cell.v`: the /f DSP multiplier.
  - `<n>_test_bench.v`.
  - `<n>.sdc`.
  - `.mif` RAM init files: register file a/b, OCI RAM, and for /f also the I/D-cache tags and the BHT.
  - Simulation adds `.dat`/`.hex` copies and `<n>_nios2_waves.do`.
  - No `.ocp` file was produced; `.ocp` is handled in unit_hw.tcl:3825.
- How the files are handed to Platform Designer: hw.tcl adds `<n>.v` as `VERILOG_ENCRYPT` when always_encrypt is set and the core is not Tiny, *unless* the generator prints "Creating plain-text RTL" (unit_hw.tcl:~3814). In both runs it printed that, so the RTL is plaintext.
- The core entry point is plaintext: `nios2_gen::create` (nios2_gen.pm:~70). It elaborates the options (nios2_opt), dispatches on core_type tiny/small/fast to nios2_{tiny,small,fast}::get_core_funcs, then calls `nios_gen::gen_cpu_logic`. The .epl is presumably a thin driver around this: it parses the arguments, does the license check ("Checking for plaintext license"), creates the Europa project and writes the files.

## 3. Modules loaded (from the openat trace of the eperlcmd process)
| Group | /f | /e |
|---|---|---|
| nios2_*.pm + generate_rtl.epl (component dir) | 40 | 40 |
| cpu_lib | 14 | 14 |
| nios_lib | 23 | 23 |
| Europa (sopc_builder_bin/europa) | 75 | 75 |
| sopc_builder_bin *.pm | 7 | 7 |
| Perl 5.8.9 stdlib | 10 (Carp, Exporter(+Heavy), Getopt::Long, constant, overload, strict, vars, warnings(+register)) | same |
| libcrypto.so.1.0.0 | 1 | 1 |

The **set of loaded modules is identical** for /f and /e, because everything is pulled in by unconditional `use` statements. The variant is chosen at run time by core_type. The only difference is the outputs: /e writes 9 files (no mult_cell, cache-tag or BHT .mif files) and its core `.v` is 186 KB versus 466 KB for /f.

## 4. Architecture map

Sources: the plaintext Perl (file:line references are to `../altera_nios2_gen2/`), the readable `altera_nios2_unit_hw.tcl` parameters, and the generated RTL of two test systems, one Nios II/f and one Nios II/e. The /f test configuration was:
- 4 KB I-cache, 2 KB D-cache
- 3×16-bit DSP multiplier, no divider
- internal interrupt controller, no shadow register sets
- no MMU/MPU/ECC
- debug enabled, with 0 hardware breakpoints, 0 data triggers and no trace

The Perl source has its comments stripped (the comment lines are left blank), so most facts below come from the code itself and from the generated Verilog.

### 4.1 How the Perl is organised
- `nios2_gen.pm` `create` picks the core through `get_core_funcs`:
  - `nios2_fast.pm` for /f
  - `nios2_tiny.pm` for /e
  - `nios2_small.pm` for a hidden "Nios II/m" (`impl` "Small", unit_hw.tcl:1048)
- The core module's `make_cpu` builds the CPU from Europa objects (`e_register`, `e_assign`, `e_mux`, `e_lpm_altsyncram`…).
- For /f, `make_cpu` (nios2_fast.pm:~120) calls `make_inst_decode`, `make_fast_pipeline`, `nios2_fe150_make_frontend` (nios2_frontend_150.pm) and `nios2_be500_make_backend` (nios2_backend_500.pm). Depending on options it then adds `nios2_mmu::make_tlb`, `make_perf_cnt`, `make_ecc_event_bus` and `make_nios2_oci`.
- The instruction set and control registers are described as data tables (`nios2_isa.pm`, `nios2_insts.pm`, `nios2_control_regs.pm`, cpu_lib `cpu_inst_*`, `cpu_control_reg*`). Decode logic is generated from these tables.
- `nios2_mmu.pm`, `nios2_mpu.pm` and `nios2_exceptions.pm` also contain `convert_to_c` routines. The same Perl therefore appears able to emit C constants, which matches the macros the BSP uses.

### 4.2 Pipeline (/f)
- **Stages:** six stages F D E M A W, with signal prefixes `F_ D_ E_ M_ A_ W_` (nios2_fast.pm:266).
- **Where things happen** (from the same description):
  - Exceptions are tracked in D/E/M/A.
  - Branches are predicted in D, resolved in E, and recovered from in M.
  - `rdctl` reads in M, `wrctl` is set up in A, and the control registers live in W.
  - Combinational custom instructions run in E, multi-cycle ones in A.
  - The divider takes its input in E. Long-latency results come back in A.
- **Stage builders:** `make_D_stage`, `make_E_stage`, `make_M_stage`, `make_A_stage`, `make_W_stage` (nios2_backend_500.pm:942–3455).
- **Stalls:** they propagate backwards. In the RTL, `F_stall = D_stall`, `E_stall = M_stall`, `M_stall = A_stall`, `A_stall = A_mem_stall`, and `D_stall = (D_dep_stall | D_rdprs_stall | E_stall) & ~M_pipe_flush`.
- **Hazards:** for each source operand, `D_srcN_hazard_{E,M,A,W}` compares register numbers (`make_reg_cmp`, backend_500:5002). D stalls only when the producer in E or M is a "late result" instruction (`D_data_depend`), i.e. a load, shift or multiply whose result is not ready in E.
- **Forwarding:** otherwise the operand is forwarded (`make_src_operands`, backend_500:5173). The D-stage mux picks, in order: `E_fwd_reg_data` (= E_alu_result), `M_fwd_reg_data`, `A_fwd_reg_data` (= A_wr_data_filtered), `W_wr_data`, then the register file.
- **Flushes** come from M (`M_pipe_flush`), which is where mispredicts and exceptions are recovered.

### 4.3 Branch prediction
- **Code:** `nios_lib/nios_brpred.pm`, called through `gen_brpred` (backend_500:3537). /f forces the type to dynamic when it is left empty (nios2_fast.pm `make_cpu`).
- **Table:** a BHT of **2-bit** counters (`bht_module`: altsyncram 256×2, initialised from `_bht_ram.mif`).
- **Size and index:** the size is set by `setting_bhtPtrSz`: 8, 12 or 13 bits, i.e. 256, 4096 or 8192 entries (unit_hw.tcl:1035). The pointer (`F_/D_/E_bht_ptr`) is built from the PC and a global history register (`M_br_cond_taken_history`); the `bht_index_pc_only` option uses the PC alone.
- **Update:** the BHT is written back from M (`M_bht_wr_*_filtered`).

### 4.4 Instruction cache
- **Code:** `nios_lib/nios_icache.pm` (`gen_instruction_cache`). The instruction master and fill logic are in `nios2_frontend_150.pm` (`gen_instruction_master`), and the cache is filled in D.
- **Organisation:** **direct-mapped, 32-byte lines**. The line size is hard-coded to 32 in unit_hw.tcl:3461.
  - For 4 KB: `ic_data_module` is 1024×32 and `ic_tag_module` is 128×14. That is 128 lines × 32 B.
  - The 14-bit tag holds the address tag plus 8 per-word valid bits.
- **Options:**
  - size: none, or 512 B to 64 KB
  - optional sequential bursts on fills (`icache_burstType`)
  - RAM block type
  - optional ECC
- **Without an I-cache** there is a "flash accelerator" instead (`nios_flash_accelerator.pm`, `fa_*` parameters): a small fully-associative line buffer.

### 4.5 Data cache
- **Code:** `nios_lib/nios_dcache.pm` (`gen_dcache`, `gen_dcache_controls`, `gen_wide_dcache`). The data master and load aligners are in backend_500 (`gen_data_master`, `gen_slow_ld_aligner`, `gen_data_ram_ld_aligner`).
- **Organisation:** **direct-mapped, write-back, write-allocate**, with a **victim buffer** that holds one dirty line during a fill (`dc_victim_module`, 8×32 = one 32-byte line; register or RAM implementation via `dcache_victim_buf_impl`).
  - For 2 KB with 32-byte lines: `dc_data_module` is 512×32 with byte enables, and `dc_tag_module` is 64×9. The 9 bits are the tag plus valid and dirty.
  - The line size comes from `dcache_lineSize_derived` (32 here). The reference guide also lists 4- and 16-byte lines.
- **Uncached accesses:** bit-31 bypass (`setting_support31bitdcachebypass`, on by default), the `ldio`/`stio` instructions, or an optional "peripheral region" (`io_regionbase`/`io_regionsize`, which can be set to bypass).
- **Fill timing:** the D-cache is accessed in M/A. Cache-fill stalls show up as `A_mem_stall` and `A_dc_fill_need_extra_stall`.

### 4.6 Tightly coupled memories
- Up to 4 instruction TCMs (`icache_numTCIM`) and 4 data TCMs (`dcache_numTCDM`).
- They are generated as extra Avalon masters (`gen_instruction_tcm_masters`, frontend_150:392; `gen_dtcm_masters`, backend_500:4058) and are read in the same stage as the cache, so they bypass it.
- None were enabled in the test, so the RTL has no `itcm*`/`dtcm*` ports.

### 4.7 Multiplier, divider, shifter
- **Multiplier** (`nios_lib/nios_mul.pm`; /f only, since `proc_get_hardware_multiply_impl` returns `no_mul` for other cores):
  - Options: None, logic elements, **3×16-bit DSP** (the default), 1×32-bit DSP, plus a 64-bit variant (`mul_32_impl`/`mul_64_impl`, hw.tcl:1190).
  - The DSP versions are pipelined (`mul_cell_pipelined = 1`) and are written to a separate file, `<n>_mult_cell.v`. In the test that file holds three `altera_mult_add` instances, which is the 3 DSP blocks in the fit report.
  - There is also a "DSP block shift/multiply" mode for Stratix-class devices (`mul_fast64_dsp`, unit_hw.tcl:95), where the DSP block does the shifts too.
- **Divider** (`nios_lib/nios_div.pm` `gen_srt2_div`; /f only): the only option is **SRT radix-2**, a multi-cycle iterative divider. Its input is taken in E and `A_div_done` releases the result in A.
- **Shifter/rotator** (`nios_lib/nios_shift_rotate.pm`):
  - "High-performance" `fast_le_shift`: a barrel shifter in E, one cycle (the `E_rot_*` signals in the RTL).
  - "Resource-optimised" `medium_le_shift`.
  - /e always uses `small_le_shift`, which shifts one bit per cycle (`proc_get_shift_rot_impl`, unit_hw.tcl:3038).
  - In R2 mode, the BMX bit-manipulation instructions share the shifter (`le_fast_shift_rot_shfcnt`).

### 4.8 Register file
- **Code:** `make_register_file` (backend_500:3563) with `nios_lib/nios_register_file_ram.pm` / `nios_sdp_ram.pm`.
- **Structure:** two identical simple-dual-port RAMs, `register_bank_a_module` and `register_bank_b_module` (each 32×32 in the test, initialised from `_rf_ram_a/b.mif`). Both are written from W with the same data, which gives two read ports (rA, rB) from 1R1W block RAM.
- **Shadow register sets:** these deepen the RAMs to 32×(n+1). The address is prefixed with the current or previous register set (`W_status_reg_crs`/`_prs`, used by `rdprs`/`wrprs`, which is the reason for the `D_rdprs_stall` path).
- **ECC:** optional on the register file (`rf_ecc_present`), with error flags and optional test-inject ports.
- **RAM type:** selectable (Automatic/M10K/MLAB…).

### 4.9 Exceptions and interrupts
- **Exception list:** `nios2_exceptions.pm` holds it, with causes and priorities. `cpu_lib/cpu_exception*.pm` generates the per-stage `*_exc_*` logic, which is resolved in A (`A_exc_any_active`, `A_exc_crst_active`).
- **Vectors:** the reset, exception, break and fast-TLB-miss vectors come from `vector_info`.
- **Internal interrupt controller** (`make_internal_interrupt_controller`, backend_500:5385): `irq[31:0]` is ANDed with `ienable` into `ipending`. A request is `status.PIE & (ipending != 0)`; R2 uses the latest PIE value from E. It is registered into M (`M_norm_intr_req`).
- **External interrupt controller** (`make_external_interrupt_controller`, backend_500:5410):
  - It replaces `irq` with an Avalon-ST input, `interrupt_controller_in`, with `eic_port_data` + `valid`.
  - The data word packs RHA (handler address), RIL (level), RNMI (non-maskable) and, when shadow sets are present, RRS (register set). These are latched into `eic_rha/ril/rnmi/rrs`.
- **Shadow register sets:** 0–63 (`setting_shadowRegisterSets`, forced to 0 on /e).

### 4.10 MMU and MPU (mutually exclusive)
- **MMU** (`nios2_mmu.pm`):
  - Main TLB: 128–1024 entries, 8 or 16 ways (`make_tlb`).
  - Micro-TLBs `make_utlb`: an instruction one of 2–8 entries, looked up in F, and a data one of 2–8 entries, compared in E and muxed in M.
  - Misses are refilled from the main TLB in D (instruction) and A (data). The TLB data path is in backend_500 `make_tlb_data`.
  - Also: 8–14-bit process ID, a fast-TLB-miss vector, and a fixed kernel region (`convert_vectors_to_kernel_region`, `fits_in_kernel_region`).
- **MPU** (`nios2_mpu.pm`):
  - Separate instruction and data regions (2+ each, minimum size 256 B–1 MB, base/limit or base/mask).
  - Checked by `gen_impu` (frontend_150:865) and `make_dmpu` (backend_500:5685).

### 4.11 ECC
- **Code:** `nios_lib/nios_ecc*.pm` and `nios_altecc_encoder.pm`, which instantiate Altera altecc encoder/decoder blocks.
- **Coverage flags in the Perl:** `rf_`, `ic_`, `dc_`, `itcm_`, `dtcm_`, `mmu_ecc_present`.
- **Errors:** decoders report "one, two or three bit" errors and recoverable flags. `make_ecc_event_bus` (nios2_fast) exports an ECC event bus, with optional test ports.

### 4.12 Custom instruction interface
- **Code:** `nios2_custom_insts.pm` (classifies combinational vs multi-cycle CIs, builds the N-field decode) and backend_500 `make_custom_instruction_master` (:4955).
- **Stages:** combinational CIs execute in E. Multi-cycle CIs start in E and return in A, with start/done handshakes.
- **Encoding:** the N field selects the CI. Extended CIs use N sub-ranges (`addr_base`/`addr_width` in `custom_inst_info`).
- With no CI connected, the RTL keeps a `dummy_ci_port` output.

### 4.13 JTAG debug module (OCI)
- **Code:** `nios2_oci*.pm`, assembled by `make_nios2_oci` (nios2_oci.pm).
- **RTL modules:**
  - `*_nios2_oci_debug`: debug control and reset request.
  - `_ocimem`: the debug ROM/RAM behind `debug_mem_slave`, initialised from `_ociram_default_contents.mif`.
  - `_avalon_reg`.
  - `_break`, `_xbrk`: instruction breakpoints.
  - `_dbrk`: data triggers.
  - `_itrace`, `_dtrace`, `_fifo`, `_pib`, `_im`: trace.
  - `_performance_monitors`.
- **JTAG side:** in separate files, `<n>_debug_slave_{tck,sysclk,wrapper}.v` (from `nios2_oci_jtag_*.pm`), using the SLD virtual JTAG hub.
- **Debug "levels":** Gen2 no longer uses the classic Nios II levels 1–4. Each feature is a separate parameter (unit_hw.tcl:1088–1098):
  - hardware breakpoints 0/2/4/6/8
  - data triggers 0/2/4/6/8
  - trace none / instruction / instruction+data
  - on-chip trace depth 128–16k, on-chip and/or off-chip
  - OCI version 1 or 2
- **When features are off:** the trace and breakpoint modules are still emitted, but their match outputs are tied to constants. For example `xbrk0_break_hit = 0` in the test RTL, so synthesis removes them.
- **Alternatives:** a third-party debugger gasket (`nios2_third_party_debugger_gasket.pm`) can replace the OCI.

### 4.14 How /e differs from /f
| | /e (Tiny) | /f (Fast) |
|---|---|---|
| Core module | nios2_tiny.pm `make_tiny_pipeline` | nios2_fast.pm + frontend_150 + backend_500 |
| Execution | Non-pipelined multi-cycle sequencer, stages F D R E W (R = register read); about 6 cycles per instruction in the guide | 6-stage pipeline with forwarding |
| Branch prediction | none | static or dynamic (BHT) |
| Caches / TCM | none | I/D cache, up to 4+4 TCMs |
| Mul / div | software emulation (no_mul/no_div forced) | DSP/LE multiplier, SRT2 divider |
| Shifter | 1 bit/cycle | 1-cycle barrel |
| Exception stages | none (`exc_stages = []`) | D E M A |
| MMU/MPU/ECC/EIC/shadow sets | not available | available |
| Generated core .v | 186 KB, 21 modules | 466 KB, 27 modules |
| Common | register banks a/b, the whole OCI, the JTAG debug slave files | same |

## 5. Cross-check against the Nios II Processor Reference Guide

This is from my knowledge of the public Gen2 guide. I did not re-download the guide for this pass.

- **Matches:**
  - /f has six stages (F D E M A W).
  - The I-cache is direct-mapped with 32-byte lines.
  - The D-cache is direct-mapped, write-back and write-allocate, with bit-31 and peripheral-region bypass.
  - Dynamic prediction uses 2-bit counters and 256/4096/8192-entry BHT options.
  - The multiplier choices are 3×16, 1×32 or LE.
  - Up to 63 shadow register sets.
  - The EIC fields are RHA, RIL, RNMI and RRS.
  - MMU TLB sizes and ways, and micro-TLB sizes.
  - The MPU has separate instruction and data regions.
  - ECC covers the register file, caches, TCMs and TLB.
  - /e has no caches or hardware mul/div.
- **Differences or things the guide doesn't say:**
  1. The generator still contains a third core, "Nios II/m" (`nios2_small.pm`, `impl` "Small"). It is hidden in Gen2 and not described in the Gen2 guide.
  2. The guide says only "hardware divider". The code shows the only implementation is SRT radix-2.
  3. The guide doesn't name /e's internal stages. The code calls them F D R E W.
  4. The "flash accelerator" option for configurations without an I-cache is barely covered by the guide.
  5. With debug features set to 0, the RTL still contains the OCI trace and breakpoint modules, with their outputs tied off. The guide only describes the functional result.
  6. The hw.tcl still lists M4K/M9K/M144K/MRAM RAM types, which belong to device families that 25.1 Std no longer supports.

## 6. Open questions (need the sealed script)
- **What the driver does around `nios2_gen::create`:**
  - which arguments it accepts beyond those seen in the execve trace
  - how it sets up the Europa project and file names
  - how it decides which outputs are written for simulation vs synthesis
- **Licensing:** what the "plaintext license" check looks for, and when an `.ocp` file would be written. Only the hw.tcl side is visible (unit_hw.tcl:~3814, :3825).
- **The `--pro_version` and `--quartus_bindir` arguments:** whether they change the output, and how.
- **Unused code:** why `nios2_backend_400.pm` and `nios2_frontend_100.pm` (Gen1 /s and /f paths?) are loaded even though neither /e nor /f calls them in these runs. Plain loading of a module doesn't show whether it is used.
- **Hidden defaults:** any config values the driver adds or overrides before calling `create`, for example `do_build_sim` and `port_list` handling.
