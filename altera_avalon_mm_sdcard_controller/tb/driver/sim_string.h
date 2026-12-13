/* =============================================================================
 * sim_string.h - tells the harness when the processor touches memory.
 *
 * Forced into every C file of the driver harness with -include, ahead of the
 * file's own first line. It routes memcpy, memset and memcmp through the
 * modelled data cache in sim_main.cpp: the harness runs the driver natively,
 * so a copy into a buffer is a host instruction it cannot see, and the model
 * needs to know that the processor wrote there - the bytes may then be sitting
 * in a dirty cache line, where the DMA master, which reads memory and not the
 * cache, will not find them.
 *
 * The driver source is compiled unmodified. Nothing here changes what the
 * three functions do, and in a build with no cache the calls do nothing.
 * ===========================================================================*/
#ifndef SDCARD_DRV_SIM_STRING_H
#define SDCARD_DRV_SIM_STRING_H

#include <string.h>
#include "sim.h"

static inline void *sim_memcpy(void *d, const void *s, size_t n)
{
    sim_cpu_reads(s, n);
    sim_cpu_writes(d, n);
    return memcpy(d, s, n);
}

static inline void *sim_memset(void *d, int c, size_t n)
{
    sim_cpu_writes(d, n);
    return memset(d, c, n);
}

static inline int sim_memcmp(const void *a, const void *b, size_t n)
{
    sim_cpu_reads(a, n);
    sim_cpu_reads(b, n);
    return memcmp(a, b, n);
}

#undef  memcpy
#undef  memset
#undef  memcmp
#define memcpy(d, s, n)  sim_memcpy((d), (s), (n))
#define memset(d, c, n)  sim_memset((d), (c), (n))
#define memcmp(a, b, n)  sim_memcmp((a), (b), (n))

#endif
