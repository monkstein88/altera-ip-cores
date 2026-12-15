#!/bin/bash
# Capture the processor configuration file(s) that hw.tcl writes into the Qsys
# temp dir during generation (they are deleted when qsys-generate exits).
# usage: capture.sh <system.qsys> <tag> [extra qsys-generate args...]
set -u
. "$(dirname "$0")/env.sh"
QSYS="$1"; TAG="$2"; shift 2
EXTRA=("$@"); [ ${#EXTRA[@]} -eq 0 ] && EXTRA=(--synthesis=VERILOG)
export QUARTUS_ROOTDIR="$Q25"
OUT="$PORT_DIR/out/qsys/$TAG"; CAP="$PORT_DIR/out/capture/$TAG"
rm -rf "$OUT" "$CAP"; mkdir -p "$OUT" "$CAP"
SYS="$(basename "$QSYS" .qsys)"
FLAG="$CAP/.running"; : > "$FLAG"
( while [ -e "$FLAG" ]; do
    for f in /tmp/alt*.dir/*/"${SYS}"_*_processor_configuration.pl; do
      [ -e "$f" ] || continue
      d="$(basename "$(dirname "$f")")"
      # the file is complete once its last line is "};"
      if [ ! -e "$CAP/$d.pl" ] && [ "$(tail -n 2 "$f" 2>/dev/null | tr -d '[:space:]')" = "};" ]; then cp "$f" "$CAP/$d.pl" 2>/dev/null; fi
    done
    sleep 0.05
  done ) &
POLLER=$!
( cd "$(dirname "$QSYS")" && "$Q25/sopc_builder/bin/qsys-generate" "$(basename "$QSYS")" "${EXTRA[@]}" \
    --output-directory="$OUT" --part=5CSEMA5F31C6 --search-path="$LIB/nios2_legacy.ipx,\$" ) > "$CAP/qsys-generate.log" 2>&1
RC=$?
rm -f "$FLAG"; wait $POLLER 2>/dev/null
grep -o 'Generation command is \[.*\]' "$CAP/qsys-generate.log" > "$CAP/commands.txt"
echo "[$TAG] qsys-generate rc=$RC, captured: $(ls "$CAP" | grep -c '\.pl$') config(s), $(wc -l < "$CAP/commands.txt") command(s), errors: $(grep -c 'Error:' "$CAP/qsys-generate.log")"
exit $RC
