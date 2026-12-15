# PATCHES.md — changes to the Quartus 18.1 Std Nios II gen2 files

> **Paths:** in this folder, `ip/nios2_legacy/` is the core folder (`../`), and the originals are in [orig/](orig/).

Pristine copies of the files I changed: `orig/*.tcl.orig`.
Everything else under `ip/nios2_legacy/` is copied byte-for-byte from Quartus 18.1 Std.

## What was copied (from /opt/intelFPGA/18.1)

| Library path | Copied from | Why |
|---|---|---|
| `ip/nios2_legacy/altera_nios2_gen2/` | `ip/altera/nios2_ip/altera_nios2_gen2/` | the component (hw.tcl, encrypted generator `generate_rtl.epl`, cpu_lib/nios_lib perl, HAL/UCOSII sw.tcl) |
| `ip/nios2_legacy/tools/linux64/eperlcmd` | `quartus/linux64/eperlcmd` | encrypted-perl interpreter; **not shipped in 25.1** |
| `ip/nios2_legacy/tools/linux64/libcrypto.so.1.0.0` | `quartus/linux64/` | eperlcmd links against OpenSSL 1.0.0, absent in 25.1 and on modern distros |
| `ip/nios2_legacy/tools/linux64/perl/lib/` | `quartus/linux64/perl/lib/` | eperlcmd is perl 5.8.9; 25.1's perl is 5.38 (incompatible std libs) |
| `ip/nios2_legacy/tools/sopc_builder_bin/{europa,perl_lib,*.pm}` | `quartus/sopc_builder/bin/` | Europa HDL perl libraries the generator uses; the 25.1 copies differ in 6 files, so I pinned the 18.1 ones |

## New files
- `ip/nios2_legacy/tools/linux64/eperl.sh` — wrapper that sets `LD_LIBRARY_PATH` to the bundled libcrypto and execs `eperlcmd`.
- `ip/nios2_legacy/nios2_legacy.ipx` — IP index made with 25.1's `ip-make-ipx --relative-vars=IPX_DIR`.

## altera_nios2_hw.tcl
Unchanged. (Its sub-components — altera_clock_bridge, altera_reset_bridge, altera_irq_bridge, altera_nios2_tmr_comparator — still ship with 25.1.)

## altera_nios2_unit_hw.tcl
1. At load time, record the library directory (`::NIOS2_LEGACY_COMPONENT_DIR`, `::NIOS2_LEGACY_TOOLS_DIR`). In 25.1, `[info script]` is empty when the file is loaded via an .ipx, so the code also tries `<dir>/altera_nios2_gen2` (found by debugging the first failure, see RESULTS.md).
2. In `sub_generate_create_processor_rtl`: `COMPONENT_DIR`/`NIOSII_GEN_MODULE_DIR` → library dir instead of `$QUARTUS_ROOTDIR/../ip/altera/nios2_ip/altera_nios2_gen2`; `SOPC_BUILDER_BIN_DIR` → `tools/sopc_builder_bin`; `perl_bin` (eperl case) → `tools/linux64/eperl.sh`; `perl_std_libs` → `tools/linux64/perl/lib`.
3. An Info message showing the resolved paths during generation.

`--quartus_bindir` passed to the generator still points at the 25.1 bin dir (unchanged).

## Diff
```diff
--- orig/altera_nios2_unit_hw.tcl.orig	2018-09-13 11:00:08.000000000 +0300
+++ ip/nios2_legacy/altera_nios2_gen2/altera_nios2_unit_hw.tcl	2026-12-09 00:35:44.435733235 +0200
@@ -1,4 +1,16 @@
 package require -exact qsys 16.1
+
+# [nios2_legacy] Remember where this library lives so generation does not depend on
+# $QUARTUS_ROOTDIR/../ip/altera/nios2_ip (removed from Quartus >= 23.x).
+# Note: when loaded through an .ipx, [info script] may name the .ipx (library root),
+# not this file, so probe both locations.
+set ::NIOS2_LEGACY_SCRIPT_PATH [info script]
+set ::NIOS2_LEGACY_COMPONENT_DIR [file normalize [file dirname [info script]]]
+if { ![file isfile [file join $::NIOS2_LEGACY_COMPONENT_DIR generate_rtl.epl]] && \
+      [file isfile [file join $::NIOS2_LEGACY_COMPONENT_DIR altera_nios2_gen2 generate_rtl.epl]] } {
+    set ::NIOS2_LEGACY_COMPONENT_DIR [file join $::NIOS2_LEGACY_COMPONENT_DIR altera_nios2_gen2]
+}
+set ::NIOS2_LEGACY_TOOLS_DIR     [file normalize [file join $::NIOS2_LEGACY_COMPONENT_DIR .. tools]]
 #-------------------------------------------------------------------------------
 # [1] CORE MODULE ATTRIBUTES
 #-------------------------------------------------------------------------------
@@ -3618,13 +3630,13 @@
     set simulation_dir          "$output_directory"
     set processor_config_file   "$output_directory/${output_name}_processor_configuration.pl"
     set QUARTUS_ROOTDIR         "$env(QUARTUS_ROOTDIR)"
-    set COMPONENT_DIR           "$QUARTUS_ROOTDIR/../ip/altera/nios2_ip/altera_nios2_gen2"
-    set SOPC_BUILDER_BIN_DIR    "$QUARTUS_ROOTDIR/sopc_builder/bin"
+    set COMPONENT_DIR           "$::NIOS2_LEGACY_COMPONENT_DIR"
+    set SOPC_BUILDER_BIN_DIR    "$::NIOS2_LEGACY_TOOLS_DIR/sopc_builder_bin"
     set CPU_LIB_DIR             "$COMPONENT_DIR/cpu_lib"
     set NIOS_LIB_DIR            "$COMPONENT_DIR/nios_lib"
     set EUROPA_DIR              "$SOPC_BUILDER_BIN_DIR/europa"
     set PERLLIB_DIR             "$SOPC_BUILDER_BIN_DIR/perl_lib"
-    set NIOSII_GEN_MODULE_DIR   "$QUARTUS_ROOTDIR/../ip/altera/nios2_ip/altera_nios2_gen2"
+    set NIOSII_GEN_MODULE_DIR   "$::NIOS2_LEGACY_COMPONENT_DIR"
     
     # Paths to normal and encypted perl scripts.
     set normal_perl_script "$COMPONENT_DIR/generate_rtl.pl"
@@ -3679,7 +3691,8 @@
 
     } elseif { [ file isfile $eperl_script ] } {
         set perl_script $eperl_script
-        set perl_bin "$QUARTUS_BINDIR/eperlcmd"
+        # [nios2_legacy] use the bundled 18.1 eperlcmd (not shipped by newer Quartus)
+        set perl_bin "$::NIOS2_LEGACY_TOOLS_DIR/linux64/eperl.sh"
 
     } else {
         send_message error "Can't find Perl script $eperl_script used to generate RTL"
@@ -3695,7 +3708,8 @@
     }
 
     # Unfortunately perl doesn't know about the path to the standard Perl include directories.
-    set perl_std_libs $QUARTUS_BINDIR/perl/lib
+    # [nios2_legacy] eperlcmd is perl 5.8.9: use the bundled 18.1 perl std libs
+    set perl_std_libs $::NIOS2_LEGACY_TOOLS_DIR/linux64/perl/lib
     if { ! [ file isdirectory $perl_std_libs ] } {
         send_message error "Can't find Perl standard libraries $perl_std_libs shipped with Quartus"
         return
@@ -3733,6 +3747,7 @@
         append exec_list "  --pro_version=1  "
     }
 
+    send_message Info "nios2_legacy: hw.tcl loaded as '$::NIOS2_LEGACY_SCRIPT_PATH', component dir '$::NIOS2_LEGACY_COMPONENT_DIR'"
     send_message Info "Starting RTL generation for module '$output_name'"
     send_message Info "  Generation command is \[$exec_list\]"
     
```
