#!/bin/bash
# Run the Nios II RTL generator once.
# usage: gen.sh <tree: core|reference> <config.pl> <mode: synth|simv|simvhdl|synthvhdl> <outdir>
#   core       this folder's core, the way altera_nios2_unit_hw.tcl runs it: tools/linux64/eperl.sh
#              with altera_nios2_gen2/generate_rtl.epl and the bundled Perl 5.8.9 libraries
#   reference  Quartus 18.1's own core: its eperlcmd, generate_rtl.epl and libraries (needs Q18)
# Writes generated files to <outdir>/gen/, the log to <outdir>/run.log, the exit code to <outdir>/rc.
# The generator asks Quartus for a Nios II licence; only with one does it write plain-text RTL.
set -u
. "$(dirname "$0")/env.sh"
TREE="$1"; CFG="$(readlink -f "$2")"; MODE="$3"; OUT="$4"
case "$TREE" in
  core)      PERL="$LIB/tools/linux64/eperl.sh"; STD="$LIB/tools/linux64/perl/lib"
             COMP="$LIB/altera_nios2_gen2"; SOPC="$LIB/tools/sopc_builder_bin"
             QROOT="${QROOT:-$Q25}"; [ -d "$QROOT" ] || QROOT="$Q18" ;;
  reference) PERL="$Q18/linux64/eperlcmd"; STD="$Q18/linux64/perl/lib"
             COMP="$Q18/../ip/altera/nios2_ip/altera_nios2_gen2"; SOPC="$Q18/sopc_builder/bin"
             QROOT="$Q18" ;;
  *) echo "gen.sh: bad tree '$TREE'" >&2; exit 2 ;;
esac
case "$MODE" in
  synth)     ARGS=(--verilog --do_build_sim=0) ;;
  simv)      ARGS=(--verilog --do_build_sim=1 --sim_dir=GENDIR) ;;
  simvhdl)   ARGS=(--vhdl --do_build_sim=1 --sim_dir=GENDIR) ;;
  synthvhdl) ARGS=(--vhdl --do_build_sim=0) ;;
  *) echo "gen.sh: bad mode '$MODE'" >&2; exit 2 ;;
esac
[ -x "$PERL" ] && [ -f "$COMP/generate_rtl.epl" ] || { echo "gen.sh: $TREE generator not found ($PERL)" >&2; exit 2; }
NAME="$(sed -n '1s/^# \(.*\) Processor Configuration File.*/\1/p' "$CFG")"
rm -rf "$OUT"; mkdir -p "$OUT/gen"; OUT="$(readlink -f "$OUT")"
ARGS=("${ARGS[@]/GENDIR/$OUT/gen/}")
cd "$OUT/gen"
# A clean environment; quartus_sh, which the generator calls for the licence, needs Quartus's own libraries.
env -i PATH=/usr/bin:/bin HOME="$HOME" LANG=C QUARTUS_ROOTDIR="$QROOT" LD_LIBRARY_PATH="$QROOT/linux64" \
  ${LM_LICENSE_FILE:+LM_LICENSE_FILE="$LM_LICENSE_FILE"} \
  "$PERL" -I "$STD" -I "$SOPC/europa" -I "$SOPC/perl_lib" -I "$SOPC" -I "$COMP/cpu_lib" -I "$COMP/nios_lib" \
  -I "$COMP" -I "$COMP" -- "$COMP/generate_rtl.epl" --name="$NAME" --dir="$OUT/gen/" \
  --quartus_bindir="$QROOT/linux64/" "${ARGS[@]}" --config="$CFG" > "$OUT/run.log" 2>&1
RC=$?
echo $RC > "$OUT/rc"
exit $RC
