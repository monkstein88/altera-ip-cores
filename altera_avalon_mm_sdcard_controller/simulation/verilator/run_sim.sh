#!/usr/bin/env bash
# =============================================================================
# run_sim.sh - regression run for the Avalon-MM SD Card Controller.
#
#   ./run_sim.sh          run everything
#   ./run_sim.sh -c       clean the build directories first
#   ./run_sim.sh phy      run only the shifter unit testbench
#                         (likewise fifo, core, driver)
#
# Exit status is 0 only if every check in every testbench passes, 1 if any
# failed, and 2 if nothing failed but a build could not run on this host (the
# driver harness's DMA builds need Linux x86-64). Verilator returns non-zero on
# an assertion failure or $fatal by itself, but each log is also grepped for the
# result marker, so a simulator that swallows the status cannot hide a failure.
# =============================================================================
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"

# Build directory. In-tree by default, which is what the other cores in this
# repository do and what the .gitignore expects.
#
# SDCARD_SIM_OBJDIR redirects it, which is needed on filesystems that permit
# writes but not unlinks - some container and network mounts do exactly that,
# and Verilator's generated makefile removes its own temporary files, so the
# build dies on `rm: Operation not permitted` a long way from the cause.
OBJROOT="${SDCARD_SIM_OBJDIR:-$HERE}"
mkdir -p "$OBJROOT"

[[ "${1:-}" == "-c" ]] && { rm -rf "$OBJROOT"/obj_dir_* 2>/dev/null; shift; }
WHICH="${1:-all}"

# ---------------------------------------------------------------------------
# Finding Verilator
#
# Two installation shapes are supported. A distro or source install puts
# `verilator` on PATH and knows its own root. A pip install
# (pip install verilator) puts the binary inside the Python package and does
# NOT set VERILATOR_ROOT, without which the wrapper cannot find its include/
# tree and fails with a misleading "Cannot find verilated.mk".
# ---------------------------------------------------------------------------
if ! command -v verilator >/dev/null 2>&1; then
    PIPROOT=$(python3 -c 'import verilator,os;print(os.path.dirname(verilator.__file__))' 2>/dev/null)
    if [ -n "${PIPROOT:-}" ] && [ -x "$PIPROOT/bin/verilator" ]; then
        export VERILATOR_ROOT="$PIPROOT"
        export PATH="$PIPROOT/bin:$PATH"
    else
        echo "error: verilator not found in PATH" >&2
        echo "       (pip install verilator, or your distro's package)" >&2
        exit 127
    fi
fi

# ---------------------------------------------------------------------------
# Discard object directories built by a Verilator that is no longer installed.
#
# Verilator's generated makefile records the ABSOLUTE path of its own
# include/verilated.cpp as a prerequisite of verilated.o. Move this tree
# between machines, or switch between a pip install and a distro one, and make
# stops with
#
#   No rule to make target '.../include/verilated.cpp', needed by 'verilated.o'
#
# BEFORE Verilator is invoked - so rebuilding never helps, and the error names
# a file nobody here asked for. These directories are gitignored, which is
# exactly why they survive everything that would otherwise clear them: a fresh
# clone does not carry them, but a moved or copied working tree does.
#
# This has already cost a debugging session once, reported as a failing
# regression that had in fact never run. Detecting it costs one find.
# ---------------------------------------------------------------------------
prune_stale_objdirs () {
    local dep want
    find "$1" -type f -name '*.d' 2>/dev/null | while IFS= read -r dep; do
        want=$(grep -ohE '/[^ :]*/include/verilated\.cpp' "$dep" 2>/dev/null | head -1)
        [ -n "$want" ] && [ ! -e "$want" ] || continue
        echo "  (discarding $(dirname "$dep") - built against a Verilator no longer present)"
        rm -rf "$(dirname "$dep")"
    done
}
prune_stale_objdirs "$OBJROOT"

# ---------------------------------------------------------------------------
# Minimum Verilator version.
#
# 5.050 or newer, matching the rest of this repository: earlier releases do not
# implement the SVA constructs the assertion files use, and what they print
# instead says nothing about the real problem.
#
# Some builds report a bare revision string rather than "Verilator X.YYY". The
# check is skipped rather than guessed at in that case - a version gate that
# fires on an unparseable string is worse than no gate.
# ---------------------------------------------------------------------------
VER=$(verilator --version 2>/dev/null | sed -n 's/^Verilator \([0-9]*\)\.\([0-9]*\).*/\1\2/p')
if [ -n "$VER" ] && [ "$VER" -lt 5050 ] 2>/dev/null; then
    echo "error: Verilator $(verilator --version | awk '{print $2}') is too old for this testbench." >&2
    echo "       5.050 or newer is required - see this core's README." >&2
    exit 127
fi

# ---------------------------------------------------------------------------
# C++20 is required by --timing.
#
# Verilator's timing support is built on C++20 coroutines. GCC 11 has them but
# not by default, and the failure is a wall of errors about std::suspend_never
# inside verilated_timing.cpp that looks like a broken Verilator install rather
# than a missing flag.
# ---------------------------------------------------------------------------
CXXSTD="-std=c++20"

# ---------------------------------------------------------------------------
# Precompiled-header workaround.
#
# Some Verilator builds - the PyPI wheel among them - ship a verilated.mk whose
# CFG_CXXFLAGS_PCH_I is EMPTY, because configure failed to detect the compiler's
# "use this precompiled header" flag. The generated rule then passes the PCH
# file as a bare argument instead of `-include <file>`, and GCC treats it as a
# linker input:
#
#   c++: error: V<top>__pch.h.fast: linker input file not found
#
# which looks like a broken build rather than a missing flag. The override below
# is applied ONLY when the installed makefile actually has the variable empty,
# so a correctly configured Verilator is left alone.
# ---------------------------------------------------------------------------
PCHFIX=()
VMK="${VERILATOR_ROOT:-}/include/verilated.mk"
if [ -f "$VMK" ] && grep -qE '^CFG_CXXFLAGS_PCH_I[[:space:]]*=[[:space:]]*$' "$VMK"; then
    PCHFIX=(-MAKEFLAGS "CFG_CXXFLAGS_PCH_I=-include")
fi

RTL=(
    "$ROOT/rtl/avalon_mm_sdcard_controller_pkg.sv"
    "$ROOT/rtl/avalon_mm_sdcard_controller_crc.sv"
    "$ROOT/rtl/avalon_mm_sdcard_controller_clkgen.sv"
    "$ROOT/rtl/avalon_mm_sdcard_controller_spi_phy.sv"
    "$ROOT/rtl/avalon_mm_sdcard_controller_fifo.sv"
    "$ROOT/rtl/avalon_mm_sdcard_controller_dma.sv"
    "$ROOT/rtl/avalon_mm_sdcard_controller_seq.sv"
    "$ROOT/rtl/avalon_mm_sdcard_controller_regs.sv"
    "$ROOT/rtl/avalon_mm_sdcard_controller.sv"
)

# Warnings waived for testbench idioms only - initialised variables written
# procedurally, blocking assignment to scoreboard counters, unused upper bits of
# task arguments. None are waived for the RTL, which lints clean under -Wall
# apart from UNUSEDPARAM on package constants a given top level does not use.
# SYNCASYNCNET is waived for the card model, which uses sd_cs_n both as an
# asynchronous reset of its shift registers and as a synchronous condition -
# exactly what a real card does, and not synthesisable RTL.
WAIVE=(
    -Wno-UNUSEDPARAM -Wno-DECLFILENAME -Wno-VARHIDDEN
    -Wno-PROCASSINIT -Wno-UNUSEDSIGNAL -Wno-BLKSEQ
    -Wno-WIDTHTRUNC -Wno-ASCRANGE -Wno-SYNCASYNCNET
    -Wno-MULTIDRIVEN -Wno-LATCH -Wno-CASEINCOMPLETE
)

fail=0
partial=0

run_tb () {
    local name="$1" top="$2"; shift 2
    local obj="$OBJROOT/obj_dir_$name"
    local log="$OBJROOT/run_$name.log"

    echo "=== $name ==="
    verilator --binary --timing --assert -j "$(nproc)" -Wall -CFLAGS "$CXXSTD" \
        "${PCHFIX[@]}" "${WAIVE[@]}" --Mdir "$obj" -o simx \
        "${RTL[@]}" "$@" --top-module "$top" > "$log" 2>&1
    if [ $? -ne 0 ]; then
        echo "  BUILD FAILED - see $log"
        grep -E '^%Error' "$log" | head -5
        fail=1
        return
    fi

    "$obj/simx" >> "$log" 2>&1
    local rc=$?
    grep -E 'clocks / | checks,' "$log" | sed 's/^/  /'

    if [ $rc -ne 0 ] || ! grep -q '\*\*\* PASS \*\*\*' "$log"; then
        echo "  FAILED - see $log"
        fail=1
    else
        echo "  PASS"
    fi
}


if [ "$WHICH" = "all" ] || [ "$WHICH" = "phy" ]; then
    run_tb phy avalon_mm_sdcard_controller_spi_phy_tb \
        "$ROOT/tb/avalon_mm_sdcard_controller_sva.sv" \
        "$ROOT/tb/avalon_mm_sdcard_controller_spi_phy_tb.sv"
fi

if [ "$WHICH" = "all" ] || [ "$WHICH" = "fifo" ]; then
    run_tb fifo avalon_mm_sdcard_controller_fifo_tb \
        "$ROOT/tb/avalon_mm_sdcard_controller_sva.sv" \
        "$ROOT/tb/avalon_mm_sdcard_controller_fifo_tb.sv"
fi

# ---------------------------------------------------------------------------
# The full-core suite runs under several configurations, and the exit status is
# the AND across all of them.
#
# These are not cosmetic variations. Each one is a different design or a
# different card, and each exercises a path the others cannot reach:
#
#   dma       the reference configuration
#   pio       USE_DMA=0. No master at all; software moves every word through
#             the DATA window, at its own pace, in every transfer. A completely
#             different FIFO client, and the only build without the DMA's logic
#             - the other builds use the window only when a test clears DMA_EN.
#   sdsc      a standard-capacity card, which is BYTE addressed. On an SDHC
#             card the block-to-address conversion is the identity, so this is
#             the only configuration in which it is tested at all.
#   tight     one block of buffer instead of two, so nothing overlaps and the
#             data path has to refill mid-transfer.
#   noburst   M0_BURST_WIDTH=1, single-beat Avalon transactions throughout.
#
# Running only the default leaves the PIO path and byte addressing entirely
# unexecuted, which is what this repository's other cores avoid by sweeping the
# parameters that change behaviour rather than the ones that change widths.
# ---------------------------------------------------------------------------
CORE_CFGS=(
    "dma:-GTB_USE_DMA=1"
    "pio:-GTB_USE_DMA=0"
    "sdsc:-GTB_HIGH_CAPACITY=0"
    "tight:-GTB_FIFO_B=512"
    "noburst:-GTB_BURST_W=1"
)

if [ "$WHICH" = "all" ] || [ "$WHICH" = "core" ]; then
    for entry in "${CORE_CFGS[@]}"; do
        name="${entry%%:*}"
        gflag="${entry#*:}"
        run_tb "core_$name" avalon_mm_sdcard_controller_tb "$gflag" \
            "$ROOT/tb/avalon_mm_sdcard_controller_sva.sv" \
            "$ROOT/tb/spi_card_model.sv" \
            "$ROOT/tb/avalon_mm_mem_model.sv" \
            "$ROOT/tb/avalon_mm_sdcard_controller_tb.sv"
    done
fi

# ---------------------------------------------------------------------------
# The HAL driver, run against the RTL.
#
# Every suite above drives the registers from SystemVerilog written to do what
# the driver does. This one runs the driver itself - HAL/src compiled with gcc,
# unmodified - with tb/driver/sim_main.cpp standing in for the processor: each
# IORD/IOWR is one Avalon-MM transfer on the csr slave, and nothing else moves
# simulated time. See tb/driver/driver_tests.c for what it checks.
#
# Its first run found two faults that every suite above had passed: the
# driver's power-up wait was a CPU spin loop that gave the card no clocks at
# all, and the sequencer opened the response window one byte early at 25 MHz.
#
#   pio_cd     no DMA, card-detect switch
#   dma_cd     DMA, switch - the DMA master dereferences the driver's own
#              buffers, so the buffer handling is the real thing
#   pio_nocd   no switch: card changes only show up as a card that stops
#              answering. Transfers are split every 3 blocks
#              (ALT_SDCARD_MAX_BLOCKS_PER_TRANSFER), so the splitting - and
#              the auto CMD12 between the pieces - runs on ordinary sizes; and
#              FatFs's sector number is 64 bits wide, as FF_LBA64 makes it.
#   dma_nocd   DMA, no switch, and split every 3 blocks like pio_nocd - so the
#              non-blocking calls, which only a DMA build can run, take their
#              transfers in pieces too. And the processor has a data cache
#              with 32-byte lines, which the harness models as the worst case
#              one allows: the DMA master may only use memory the driver has
#              flushed, and may only write into lines the buffer wholly owns.
#              Every Nios II example system in this repository has such a
#              cache, and until this build did, a driver that never flushed
#              anything passed every test here. dma_cd keeps the processor
#              without one, where a word-aligned buffer is all the DMA needs.
#   slow_cpu   pio_cd's build again with SLOW_CPU extra clock cycles per access.
#              A word read through DATA costs one DATA read, SLOW_CPU + 1
#              clocks - the driver reads STATUS once per batch of words -
#              against the card's 4 x 8 x 2 x 2 = 128 at the driver's run
#              divider of 2. So 300 is 301 a word, more than twice as slow as the
#              card, and every multi-block read has to wait for the processor.
#              This run used 40, with a loop that also read STATUS before every
#              word: 82 a word, faster than the card, so it never waited, and the
#              core it passed dropped bytes behind a passing CRC whenever it did.
#              The harness now fails a run at twice the card's time per word or
#              slower in which no read block was held, and one in which a word
#              costs more than about one bus access.
#   no_delay   pio_cd's and dma_cd's builds again with no clock cycles between
#              one bus access and the next. The core used to show a command as
#              busy two cycles after its CMD write, and LEVEL to miss a DATA word
#              for a cycle, so a driver trusting a STATUS read made straight after
#              either went wrong: the first version of this driver could not
#              identify a card here. STATUS now counts both from that cycle; the
#              runs stay, since nothing else reads that fast.
#
# The FatFs disk I/O glue in software/fatfs is linked into every build, compiled
# against stand-ins for FatFs's two headers (tb/driver/fatfs_stub), and called
# the way FatFs calls it.
# ---------------------------------------------------------------------------
SLOW_CPU=300

# name : DMA : card-detect switch : data cache line size, 0 for none : -D options
DRIVER_CFGS=(
    "pio_cd:0:1:0:"
    "dma_cd:1:1:0:"
    "pio_nocd:0:0:0:-DALT_SDCARD_MAX_BLOCKS_PER_TRANSFER=3u -DSDCARD_STUB_LBA64"
    "dma_nocd:1:0:32:-DALT_SDCARD_MAX_BLOCKS_PER_TRANSFER=3u"
)

# Runs one harness binary and classifies the result. Exit 2 from the harness is
# its own "cannot run here", which is neither a pass nor a failure.
run_driver_bin () {
    local name="$1" bin="$2" log="$3"; shift 3
    echo "=== driver_$name ==="
    "$bin" "$@" >> "$log" 2>&1
    local rc=$?
    grep -E 'checks,|NOT RUN' "$log" | sed 's/^/  /'
    if [ $rc -eq 2 ] && grep -q 'NOT RUN' "$log"; then
        echo "  NOT RUN on this host"
        partial=1
    elif [ $rc -ne 0 ] || ! grep -q '\*\*\* PASS \*\*\*' "$log"; then
        echo "  FAILED - see $log"
        fail=1
    else
        echo "  PASS"
    fi
}

build_driver () {
    local name="$1" dma="$2" cd="$3" dcache="$4" cdefs="$5"
    local obj="$OBJROOT/obj_dir_driver_$name"
    local log="$OBJROOT/run_driver_$name.log"
    local CINC=(-I "$ROOT/tb/driver/stubs" -I "$ROOT/tb/driver"
                -I "$ROOT/tb/driver/fatfs_stub"
                -I "$ROOT/HAL/inc" -I "$ROOT/inc")
    local CSRC=("driver:$ROOT/HAL/src/altera_avalon_mm_sdcard_controller.c"
                "tests:$ROOT/tb/driver/driver_tests.c"
                "diskio:$ROOT/software/fatfs/diskio_altera_sdcard.c")
    local c

    mkdir -p "$obj"
    : > "$log"
    # The C sources are compiled here, outside Verilator's makefile, which
    # therefore does not know the executable depends on them: an object that
    # changed does not relink it, and the run tests the PREVIOUS driver. That
    # happened while this section was being written. Removing the executable is
    # what makes the link unconditional.
    rm -f "$obj/simx"
    # -Werror: the driver is held to "clean under -Wall -Wextra" elsewhere, and
    # the harness must not be the place a warning is allowed to hide.
    # sim_string.h is forced in ahead of each file: it tells the modelled data
    # cache when the processor copies into or out of a buffer, which a driver
    # run natively would otherwise do unseen. The sources are not modified.
    for c in "${CSRC[@]}"; do
        # $cdefs is deliberately unquoted: it is a list of -D options.
        # shellcheck disable=SC2086
        if ! gcc -std=c99 -O1 -g -Wall -Wextra -Werror $cdefs \
                -DSDCARD_CFG_DCACHE="$dcache" "${CINC[@]}" \
                -include "$ROOT/tb/driver/sim_string.h" \
                -c -o "$obj/${c%%:*}.o" "${c#*:}" >> "$log" 2>&1; then
            echo "=== driver_$name ==="
            echo "  BUILD FAILED (${c#*:}) - see $log"
            grep -E 'error|warning' "$log" | head -5
            fail=1
            return 1
        fi
    done

    verilator --cc --exe --build --assert -j "$(nproc)" -Wall \
        "${PCHFIX[@]}" "${WAIVE[@]}" +define+SDCARD_DPI_MEM \
        -GUSE_DMA="$dma" -GUSE_CARD_DETECT="$cd" \
        -CFLAGS "$CXXSTD -DSDCARD_CFG_DMA=$dma -DSDCARD_CFG_CD=$cd -DSDCARD_CFG_DCACHE=$dcache -I$ROOT/tb/driver -I$ROOT/tb/driver/stubs" \
        -LDFLAGS "-no-pie -pthread" \
        --Mdir "$obj" -o simx \
        "${RTL[@]}" \
        "$ROOT/tb/avalon_mm_sdcard_controller_sva.sv" \
        "$ROOT/tb/spi_card_model.sv" \
        "$ROOT/tb/avalon_mm_mem_model.sv" \
        "$ROOT/tb/avalon_mm_sdcard_controller_drv_top.sv" \
        "$ROOT/tb/driver/sim_main.cpp" \
        "$obj/driver.o" "$obj/tests.o" "$obj/diskio.o" \
        --top-module avalon_mm_sdcard_controller_drv_top >> "$log" 2>&1
    if [ $? -ne 0 ]; then
        echo "=== driver_$name ==="
        echo "  BUILD FAILED - see $log"
        grep -E '^%Error|error:' "$log" | head -5
        fail=1
        return 1
    fi
    return 0
}

if [ "$WHICH" = "all" ] || [ "$WHICH" = "driver" ]; then
    for entry in "${DRIVER_CFGS[@]}"; do
        IFS=: read -r name dma cd dcache cdefs <<< "$entry"
        if build_driver "$name" "$dma" "$cd" "$dcache" "$cdefs"; then
            run_driver_bin "$name" "$OBJROOT/obj_dir_driver_$name/simx" \
                "$OBJROOT/run_driver_$name.log"
        fi
    done
    if [ -x "$OBJROOT/obj_dir_driver_pio_cd/simx" ]; then
        : > "$OBJROOT/run_driver_slow_cpu.log"
        run_driver_bin slow_cpu "$OBJROOT/obj_dir_driver_pio_cd/simx" \
            "$OBJROOT/run_driver_slow_cpu.log" "+cpu=$SLOW_CPU"
    fi
    for b in pio_cd dma_cd; do
        if [ -x "$OBJROOT/obj_dir_driver_$b/simx" ]; then
            : > "$OBJROOT/run_driver_no_delay_$b.log"
            run_driver_bin "no_delay_$b" "$OBJROOT/obj_dir_driver_$b/simx" \
                "$OBJROOT/run_driver_no_delay_$b.log" +cpu=0
        fi
    done
fi

# ---------------------------------------------------------------------------
# Every check actually ran - no more and no fewer than the source contains.
#
# doc/tools/check_facts.py derives the README's check counts from the number
# of check() call sites in the core and fifo testbenches, which is only valid
# while every check is a straight-line call. A check placed inside a loop runs
# several times from one call site, the derived count falls short of the real
# one, and nothing that reads only the source can tell. This runner is the one
# place that sees both numbers, so the equivalence is enforced here.
# ---------------------------------------------------------------------------
static_checks () {
    grep -cE '^[[:space:]]+(check|check_noerr)\(' "$1"
}
for pair in "core_dma:tb/avalon_mm_sdcard_controller_tb.sv" \
            "fifo:tb/avalon_mm_sdcard_controller_fifo_tb.sv" \
            "driver_pio_cd:tb/driver/driver_tests.c" \
            "driver_dma_nocd:tb/driver/driver_tests.c"; do
    lg="$OBJROOT/run_${pair%%:*}.log"
    [ -f "$lg" ] || continue
    ran=$(grep -oE '=== [0-9]+ checks' "$lg" | grep -oE '[0-9]+' | tail -1)
    src=$(static_checks "$ROOT/${pair#*:}")
    if [ -n "$ran" ] && [ "$ran" != "$src" ]; then
        echo "  FAIL  ${pair#*:}: $ran checks ran but the source has $src call sites"
        echo "        - a check inside a loop? It breaks the README's derived count."
        fail=1
    fi
done

echo
if [ $fail -ne 0 ]; then
    echo "*** REGRESSION FAILED ***"
    exit 1
elif [ $partial -ne 0 ]; then
    echo "ALL TESTBENCHES THAT RAN PASS - BUT SOME COULD NOT RUN ON THIS HOST"
    exit 2
fi
echo "ALL TESTBENCHES PASS"
exit 0
