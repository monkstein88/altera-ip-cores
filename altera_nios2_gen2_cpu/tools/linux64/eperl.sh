#!/bin/sh
# Wrapper for the Quartus 18.1 encrypted-perl interpreter (eperlcmd).
# Quartus 25.1 no longer ships eperlcmd; it needs the bundled OpenSSL 1.0.0 libcrypto.
HERE="$(cd "$(dirname "$0")" && pwd)"
LD_LIBRARY_PATH="$HERE${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LD_LIBRARY_PATH
exec "$HERE/eperlcmd" "$@"
