#!/bin/bash
# Check a run against golden.sha256: every generated file and exit code of all 236 runs (59
# processor configurations in 4 modes), as Quartus 18.1's own core writes them.
# usage: check_golden.sh core         this folder's core, after ./matrix.sh core (Quartus 18.1 not needed)
#        check_golden.sh reference    a rebuilt 18.1 reference, after ./matrix.sh reference
set -u
. "$(dirname "$0")/env.sh"
L="${1:?usage: check_golden.sh <core|reference>}"; D="$PORT_DIR/out/$L"
[ -d "$D" ] || { echo "check_golden.sh: no run in $D; first: ./matrix.sh $L" >&2; exit 2; }
cd "$D" || exit 2
SUMS="$PORT_DIR/golden.sha256"; total=$(wc -l < "$SUMS")
bad="$(sha256sum -c --quiet "$SUMS" 2>/dev/null | sed -n 's/: FAILED.*//p')"
extra="$(comm -13 <(cut -c67- "$SUMS" | sort) <(find . -type f ! -name run.log | sort))"
nbad=$(printf '%s' "$bad" | grep -c .); nextra=$(printf '%s' "$extra" | grep -c .)
[ -n "$bad" ] && printf '%s\n' "$bad" | head -20 | sed 's/^/  wrong or missing: /'
[ -n "$extra" ] && printf '%s\n' "$extra" | head -20 | sed 's/^/  not in 18.1:      /'
echo "### $L: $total entries checked, $nbad wrong or missing, $nextra extra files"
[ "$nbad" -eq 0 ] && [ "$nextra" -eq 0 ]
