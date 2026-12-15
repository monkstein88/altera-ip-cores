# Common paths for the generator harness. Source this file.
PORT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"     # this folder (verification/)
LIB="$(cd "$PORT_DIR/.." && pwd)"                            # the core: altera_nios2_gen2/ and tools/
Q25="${Q25:-/opt/altera/25.1std/quartus}"                    # Quartus 25.1 Standard
Q18="${Q18:-/opt/intelFPGA/18.1/quartus}"                    # Quartus 18.1 Standard: the reference
