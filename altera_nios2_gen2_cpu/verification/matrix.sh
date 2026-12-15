#!/bin/bash
# Run the generator for every processor configuration (configs/ and configs_x/) in all 4 modes.
# usage: matrix.sh reference            build out/reference with Quartus 18.1's own core
#        matrix.sh core [config-glob]   run this folder's core into out/core, then compare every run with
#                                       out/reference: generated files, exit code, log messages
# env: JOBS (parallel runs, default 8)
set -u
. "$(dirname "$0")/env.sh"
TREE="${1:?usage: matrix.sh <reference|core> [config-glob]}"; GLOB="${2:-*}"
cd "$PORT_DIR" || exit 2
list() { for d in configs configs_x; do for c in $d/$GLOB.pl; do [ -f "$c" ] || continue; t=$(basename "$c" .pl)
         for m in synth simv simvhdl synthvhdl; do echo "$c $m $t"; done; done; done; }
list | xargs -P "${JOBS:-8}" -L1 bash -c './gen.sh "'"$TREE"'" "$0" "$1" "out/'"$TREE"'/$2/$1" >/dev/null 2>&1; true'
n=$(list | wc -l); nolic=$(list | while read -r c m t; do grep -q 'Plaintext license found' "out/$TREE/$t/$m/run.log" || echo x; done | wc -l)
[ "$nolic" -gt 0 ] && echo "WARNING: $nolic of $n runs found no Nios II licence, so their RTL is encrypted or evaluation RTL: the comparison does not apply"
if [ "$TREE" = reference ]; then echo "### reference: $n runs built in out/reference; check it with ./check_golden.sh reference"; exit 0; fi
if [ ! -d out/reference ]; then echo "### $TREE: $n runs in out/$TREE; no out/reference to compare with: use ./check_golden.sh $TREE"; exit 0; fi
# Log messages without timestamps, output paths, Perl addresses and source line numbers.
norm() { sed -E "s#[^' ]*/out/[^/]+/#OUT/#g; s/^\# [0-9.]+ [0-9:]+ \(\*\)/#/; s/HASH\(0x[0-9a-f]+\)/HASH(0x)/g; s/ at \S+ line [0-9]+\.?//" "$1"; }
same=0; diffn=0
while read -r c m t; do
  r=out/reference/$t/$m; o=out/$TREE/$t/$m
  if diff -rq "$r/gen" "$o/gen" >/dev/null 2>&1 && [ "$(cat "$r/rc")" = "$(cat "$o/rc")" ] && diff -q <(norm "$r/run.log") <(norm "$o/run.log") >/dev/null; then same=$((same+1))
  else diffn=$((diffn+1)); echo "DIFF $t/$m: rc $(cat "$r/rc" 2>/dev/null)->$(cat "$o/rc" 2>/dev/null), files: $(diff -rq "$r/gen" "$o/gen" 2>/dev/null | wc -l), log lines: $(diff <(norm "$r/run.log") <(norm "$o/run.log") 2>/dev/null | grep -c '^[<>]')"; fi
done < <(list)
echo "### $TREE: $same of $n runs identical to the 18.1 reference, $diffn different"
[ "$diffn" -eq 0 ]
