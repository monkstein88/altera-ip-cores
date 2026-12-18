# What was taken from Quartus 18.1, and what was changed

Everything in `altera_nios2_gen2/` and `tools/`, except the new `tools/linux64/eperl.sh`, was copied
from an installed Quartus Prime 18.1 Standard. Most of it is Intel's; the OpenSSL, Perl and Microsoft
runtime libraries are third-party parts that Intel ships. This page says where each part came from
and why it is needed, and what was changed. The complete list of changed files, and whose each part
is, is in [`../NOTICE`](../NOTICE).

## What was copied

| Here | From Quartus 18.1 Standard | Why |
|---|---|---|
| `altera_nios2_gen2/` | `ip/altera/nios2_ip/altera_nios2_gen2/` | the component: the hw.tcl files, the encrypted generator `generate_rtl.epl`, the `cpu_lib/` and `nios_lib/` Perl, and the HAL, UCOSII and UCOSIII software support |
| `tools/linux64/eperlcmd` | `quartus/linux64/eperlcmd` | the interpreter that runs the encrypted generator; **not shipped in 25.1** |
| `tools/linux64/libcrypto.so.1.0.0` | `quartus/linux64/` | `eperlcmd` links against `libcrypto.so.1.0.0` (OpenSSL 1.0.2r), which 25.1 and current Linux distributions no longer have |
| `tools/linux64/perl/lib/` | `quartus/linux64/perl/lib/` | `eperlcmd` is Perl 5.8.9; 25.1's Perl is 5.38, whose standard libraries do not fit it |
| `tools/win64/` (`eperlcmd.exe`, `libeay32.dll`, `msvcr120.dll`, `msvcp120.dll`) | `quartus/bin64/` of 18.1 Standard **for Windows** (18.1.1 build 646) | the same interpreter for Windows, and the three DLLs it imports that Windows does not provide itself: OpenSSL and the Visual C++ 2013 runtime. See *Windows* below |
| `tools/sopc_builder_bin/` (`europa/`, `perl_lib/`, `*.pm`) | `quartus/sopc_builder/bin/` | the Europa Perl libraries the generator builds the RTL with. 25.1 still has them, but six of its `europa/` files have changed, so the 18.1 ones are kept |

## What 25.1 Standard still has, and does not need replacing

- The components the processor instantiates: `altera_clock_bridge`, `altera_reset_bridge`,
  `altera_irq_bridge` and `altera_nios2_tmr_comparator`.
- The Nios II software tools, `nios2eds/`.
- `quartus/common/misc/outdated_ip/altera_nios2_gen2.odip`, which marks versions 1.0 to 23.1 of the
  component with an end-of-life icon. It blocks nothing.
- `ip/altera/altera_nios2_gen2_rtl/`, an encrypted module that nothing in 25.1 refers to. This core does
  not use it.

## New files

- `tools/linux64/eperl.sh`: puts the bundled `libcrypto` on `LD_LIBRARY_PATH` and starts `eperlcmd`.
- `nios2_legacy.ipx`: the index Platform Designer reads, made with 25.1's
  `ip-make-ipx --relative-vars=IPX_DIR`.
- `.gitattributes`: see *Windows* below.

## altera_nios2_hw.tcl

Unchanged.

## altera_nios2_unit_hw.tcl

The only Intel file changed for the port. [The difference](altera_nios2_unit_hw.tcl.diff) is four edits:

1. **Where the core is.** At load time the script records its own folder
   (`::NIOS2_LEGACY_COMPONENT_DIR`) and the `tools/` folder beside it (`::NIOS2_LEGACY_TOOLS_DIR`).
   In 25.1, `[info script]` is empty when the file is loaded through an `.ipx`, and the folder then
   resolves one level too high, so the script also looks in `<folder>/altera_nios2_gen2`. Without
   that, the first generation in 25.1 stopped with *"Can't find Perl script .../generate_rtl.epl"*.
2. **Paths.** In `sub_generate_create_processor_rtl`, the component and the Europa libraries are taken
   from those two folders instead of from `$QUARTUS_ROOTDIR/../ip/altera/nios2_ip/altera_nios2_gen2`
   and `$QUARTUS_ROOTDIR/sopc_builder/bin`, and the Perl standard libraries from
   `tools/linux64/perl/lib`.
3. **The interpreter.** `tools/linux64/eperl.sh` on Linux and `tools/win64/eperlcmd.exe` on Windows,
   instead of `eperlcmd` in the Quartus installation.
4. **A message** in the generation log saying which copy of the core was used.

`--quartus_bindir`, which the generator uses to ask Quartus for the Nios II licence, still points at
the Quartus that is running.

## Windows

Added on 2026-12-18, on a Windows 11 machine with Quartus 18.1.1 Standard and 25.1 Standard installed.

- **The program.** 18.1 for Windows ships `quartus/bin64/eperlcmd.exe`, the same Perl 5.8.9. Its
  import table names three DLLs that are not part of Windows: `LIBEAY32.dll` (OpenSSL 1.0.2r),
  `MSVCR120.dll` and `MSVCP120.dll` (the Visual C++ 2013 runtime). 18.1 keeps all three in `bin64/`;
  25.1 has none of them. Windows looks in a program's own folder first, so with the three beside it
  no starter script is needed. `bin64/eperl.dll` is not imported by `eperlcmd.exe` and was not copied.
- **One more runtime, not bundled.** `libeay32.dll` in turn needs `VCRUNTIME140.dll`, the Visual C++
  2015-or-later runtime. It is not part of Windows, 18.1 does not ship it, and it is not here: it
  comes from an installed Microsoft Visual C++ Redistributable, and 25.1 has a copy in
  `quartus/bin64`. The test machine has that redistributable installed.
- **The generator script.** 18.1 for Windows ships a different `generate_rtl.epl` file (39,880 bytes;
  the Linux one here is 38,616). `eperlcmd.exe` runs the Linux file as it is, and with either file the
  output is the same, so the core keeps the one file it had.
- **The Perl libraries.** `quartus/bin64/perl/lib/` of 18.1 for Windows is the same tree, file for
  file, as the `quartus/linux64/perl/lib/` already here; it carries the `MSWin32-x64-multi-thread`
  folder next to the Linux ones. Windows uses the copy in `tools/linux64/perl/lib/`.
- **hw.tcl.** The script already knew which system it runs on (`$PLATFORM`) and already appended
  `.exe` on Windows; the interpreter is now chosen with it. Nothing else changed.
- **Line endings.** `.gitattributes` in the core's folder turns line-ending conversion off for
  everything in it. A Windows checkout with `core.autocrlf=true` otherwise rewrites every text file
  with CRLF: Intel's files stop being the bytes 18.1 ships, and `tools/linux64/eperl.sh` stops running
  on Linux.
- **What the generator writes on Windows.** Text files with CRLF line endings, as 18.1's own does
  there. [`../verification/README.md`](../verification/README.md) has the comparison with 18.1 and
  with the Linux output.
