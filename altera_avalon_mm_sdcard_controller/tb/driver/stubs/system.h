/* What the BSP's system.h says about the processor's data cache, for the
 * harness. SDCARD_CFG_DCACHE is the line size in bytes that this build was
 * given, 0 for a processor with no data cache - which is also what a real
 * system.h says for one: NIOS2_DCACHE_SIZE 0 and NIOS2_DCACHE_LINE_SIZE 0.
 * The size is sixteen lines; nothing in the driver depends on it beyond its
 * being non-zero. */
#ifndef __SYSTEM_H_
#define __SYSTEM_H_
#ifndef SDCARD_CFG_DCACHE
#define SDCARD_CFG_DCACHE 0
#endif
#define NIOS2_DCACHE_LINE_SIZE  SDCARD_CFG_DCACHE
#define NIOS2_DCACHE_SIZE       (SDCARD_CFG_DCACHE * 16)
#endif
