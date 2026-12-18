#!/usr/bin/env bash
# =============================================================================
# build.sh - build the Nios II test system for the DE0-Nano, and run it.
#
#   ./build.sh          the hardware: Platform Designer system, then Quartus
#   ./build.sh qsys     just regenerate the Platform Designer system
#   ./build.sh fpga     just the Quartus compile
#   ./build.sh sw       the BSP and the board-check program (software/main.c)
#   ./build.sh run      load the FPGA, download the program, show its output
#   ./build.sh clean    remove build artifacts (leaves nios_sys.qsys)
#
# WHICH SHELL. Linux: any shell. Windows: Git Bash for everything except "sw".
# The BSP's makefiles need a POSIX make that understands Windows drive paths,
# which Git Bash does not have, so on Windows "sw" has to run in a Cygwin shell
# that has make, the Nios II tools on PATH, and turns Cygwin paths into Windows
# ones for the BSP tools. That is what it was tested in; the other steps work
# there as well.
# WSL with a Windows Quartus does not work, for any step: WSL is Linux, and a
# Windows Quartus has no Linux programs. That rules out the Nios II Command
# Shell as Quartus 25.1 installs it, which runs in WSL, and "bash" typed in
# PowerShell or cmd, which is usually WSL too. Start Git Bash instead.
#
# WHICH QUARTUS is taken from QUARTUS_ROOTDIR, the variable Quartus itself
# uses; it names the "quartus" folder of the installation, for example
# /opt/altera/25.1std/quartus or C:\altera\25.1std\quartus. The Nios II
# software tools are taken from SOPC_KIT_NIOS2 (the "nios2eds" folder) when it
# is set, and from PATH otherwise. Nothing else is assumed about where Quartus
# lives.
#
# QUARTUS 25.1 STANDARD is what this is for. It no longer ships the Nios II
# processor IP - ip/altera/nios2_ip/ is empty there - so the CPU comes from
# this component, through the search path below. Quartus 18.1 should work as
# well (only its Platform Designer step was tried); it has its own copy of the
# same CPU, and the search path below puts this component first.
# =============================================================================
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CORE="$(cd "$HERE/../.." && pwd)"       # the altera_nios2_gen2_cpu component
SOPCINFO="$HERE/qsys/nios_sys.sopcinfo"

: "${QUARTUS_ROOTDIR:?set QUARTUS_ROOTDIR to the quartus folder of your installation}"

if grep -qi microsoft /proc/version 2>/dev/null && [ ! -x "$QUARTUS_ROOTDIR/bin/quartus_sh" ]; then
    echo "error: WSL with a Windows Quartus is not supported: WSL is Linux, and a Windows Quartus has no Linux programs." >&2
    echo "       Use Git Bash (and a Cygwin shell for './build.sh sw')." >&2
    exit 1
fi

# Windows programs want Windows paths, and Quartus keeps its programs in bin64
# there. On Linux they are in bin.
OS="$(uname -s)"
case "$OS" in
    MINGW*|MSYS*|CYGWIN*)
        QROOT="$(cygpath -u "$QUARTUS_ROOTDIR")"
        NIOS2EDS="${SOPC_KIT_NIOS2:+$(cygpath -u "$SOPC_KIT_NIOS2")}"
        CORE="$(cygpath -m "$CORE")"
        SOPCINFO="$(cygpath -m "$SOPCINFO")"
        BIN="$QROOT/bin64"; GNU=H-x86_64-mingw32 ;;
    *)
        QROOT="$QUARTUS_ROOTDIR"
        NIOS2EDS="${SOPC_KIT_NIOS2:-}"
        BIN="$QROOT/bin"; GNU=H-x86_64-pc-linux-gnu ;;
esac
QSYS="$QROOT/sopc_builder/bin"

# The Nios II tools call each other by bare name, so they have to be on PATH.
# They go at the end: a Nios II Command Shell has already put its own tools,
# and its own make, in front.
if [ -n "$NIOS2EDS" ]; then
    PATH="$PATH:$NIOS2EDS/sdk2/bin:$NIOS2EDS/bin:$NIOS2EDS/bin/gnu/$GNU/bin:$BIN"
fi

# Where Platform Designer and the BSP generator look for components. The CPU,
# and the software support that goes with it, is found here, through its index,
# rather than through your global IP settings, so this builds the same way on
# any machine. If your global search path also contains another copy of the
# Nios II core, Platform Designer sees two: keep only one.
SEARCH="$CORE/nios2_legacy.ipx,\$"

step_qsys() {
    echo "=== Platform Designer system ==="
    cd "$HERE/qsys"
    "$QSYS/qsys-script" --script=build_system.tcl --search-path="$SEARCH"
    # Platform Designer on Windows writes part of the saved system with CRLF
    # line endings. Take them out, so that the tracked nios_sys.qsys is the same
    # file whichever system built it.
    tr -d '\r' < nios_sys.qsys > nios_sys.qsys.lf && mv nios_sys.qsys.lf nios_sys.qsys
    "$QSYS/qsys-generate" nios_sys.qsys --synthesis=VERILOG --part=EP4CE22F17C6 \
        --search-path="$SEARCH" --output-directory=nios_sys
}

step_fpga() {
    echo "=== Quartus ==="
    cd "$HERE/quartus"
    "$BIN/quartus_sh" --flow compile de0_nano_nios
}

step_sw() {
    case "$OS" in MINGW*|MSYS*)
        echo "error: on Windows, './build.sh sw' does not work in Git Bash: the BSP's makefiles need" >&2
        echo "       a make that understands Windows drive paths. Run it in a Cygwin shell that has" >&2
        echo "       make and the Nios II tools on PATH. See the comments at the top of this script." >&2
        exit 1 ;;
    esac
    [ -f "$HERE/qsys/nios_sys.sopcinfo" ] || { echo "error: no nios_sys.sopcinfo - run './build.sh qsys' first" >&2; exit 1; }

    # Quartus 25.1 has no Nios II processor of its own, so it has no HAL support
    # for one either. --librarian-path adds this component, which carries it, to
    # the places the BSP generator looks; "$" keeps the standard ones.
    echo "=== BSP ==="
    cd "$HERE/software"
    rm -rf bsp
    nios2-bsp hal bsp "$SOPCINFO" --librarian-path "$SEARCH" \
        --cmd set_setting hal.enable_small_c_library true \
        --cmd set_setting hal.enable_reduced_device_drivers true \
        --cmd set_setting hal.stdout jtag_uart \
        --cmd set_setting hal.stderr jtag_uart \
        --cmd set_setting hal.stdin jtag_uart \
        --cmd set_setting hal.sys_clk_timer timer \
        --default_sections_mapping onchip_ram

    echo "=== program ==="
    rm -rf obj Makefile board_check.elf
    nios2-app-generate-makefile --bsp-dir bsp --elf-name board_check.elf \
        --src-files main.c --set APP_CFLAGS_OPTIMIZATION "-Os"
    make
}

step_run() {
    if [ ! -f "$HERE/quartus/output_files/de0_nano_nios.sof" ]; then
        if [ -f "$HERE/quartus/output_files/de0_nano_nios_time_limited.sof" ]; then
            echo "error: only a time-limited bitstream was built: this Quartus has no licence for the Nios II/f." >&2
        else
            echo "error: no bitstream - run './build.sh' first" >&2
        fi
        exit 1
    fi
    [ -f "$HERE/software/board_check.elf" ] || { echo "error: no program - run './build.sh sw' first" >&2; exit 1; }

    # Into the FPGA's RAM, over JTAG: it lasts until power-off, and the board's
    # flash, with whatever it holds, is not touched. The file is named without
    # its folder because quartus_pgm reads an "@" in a path as part of its own
    # syntax.
    echo "=== loading the FPGA ==="
    cd "$HERE/quartus/output_files"
    "$BIN/quartus_pgm" -m jtag -o "p;de0_nano_nios.sof"

    echo "=== downloading and starting the program ==="
    cd "$HERE/software"
    nios2-download -g board_check.elf

    echo "=== its output, over the JTAG UART (Ctrl-C to stop) ==="
    "$BIN/nios2-terminal"
}

step_clean() {
    rm -rf "$HERE/qsys/nios_sys" "$HERE/qsys/.qsys_edit" "$HERE/qsys"/*.sopcinfo \
           "$HERE/quartus/db" "$HERE/quartus/incremental_db" "$HERE/quartus/output_files" \
           "$HERE/quartus"/*.qws \
           "$HERE/software/bsp" "$HERE/software/obj" "$HERE/software/Makefile" \
           "$HERE/software"/*.elf "$HERE/software"/*.map "$HERE/software"/*.objdump
    echo "cleaned (nios_sys.qsys kept - it is tracked)"
}

case "${1:-all}" in
    qsys)  step_qsys ;;
    fpga)  step_fpga ;;
    sw)    step_sw ;;
    run)   step_run ;;
    clean) step_clean ;;
    all)   step_qsys; step_fpga ;;
    *) echo "usage: $0 [all|qsys|fpga|sw|run|clean]" >&2; exit 1 ;;
esac
echo "done."
