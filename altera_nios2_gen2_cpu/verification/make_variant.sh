#!/bin/bash
# Build a Qsys test system for one CPU variant and capture its generator config.
# usage: make_variant.sh <tag> '<tcl lines setting cpu parameters>' ['<extra tcl before validate>']
set -u
. "$(dirname "$0")/env.sh"
TAG="$1"; CPU_TCL="$2"; EXTRA_TCL="${3:-}"
SYS="nios_$TAG"
export QUARTUS_ROOTDIR="$Q25"
D="$PORT_DIR/systems/$TAG"; rm -rf "$D"; mkdir -p "$D"
sed -e "s/create_system nios_sys/create_system $SYS/" -e "s/save_system nios_sys.qsys/save_system $SYS.qsys/" \
    -e "/^validate_system/i $(printf '%s' "$CPU_TCL $EXTRA_TCL" | sed 's/[&/\]/\\&/g')" \
    "$LIB/example/de1_soc_nios/qsys/build_system.tcl" > "$D/make_sys.tcl"
( cd "$D" && "$Q25/sopc_builder/bin/qsys-script" --script=make_sys.tcl --search-path="$LIB/nios2_legacy.ipx,\$" > qsys-script.log 2>&1 )
if [ ! -e "$D/$SYS.qsys" ]; then echo "[$TAG] qsys-script FAILED: $(grep -m2 -iE 'error' "$D/qsys-script.log")"; exit 1; fi
"$PORT_DIR/capture.sh" "$D/$SYS.qsys" "$TAG" --synthesis=VERILOG
CFG="$(ls "$PORT_DIR/out/capture/$TAG/"*.pl 2>/dev/null | head -1)"
if [ -n "$CFG" ]; then cp "$CFG" "$PORT_DIR/configs/$TAG.pl"; else echo "[$TAG] no config captured: $(grep -m3 'Error' "$PORT_DIR/out/capture/$TAG/qsys-generate.log")"; fi
