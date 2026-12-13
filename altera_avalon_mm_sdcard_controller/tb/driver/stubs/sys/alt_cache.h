/* The HAL's data-cache flush, for the harness. On the target it writes back
 * and invalidates every cache line the range touches; here sim_main.cpp
 * records the range in its model of the cache, which is what decides whether
 * the DMA master may use that memory. See THE DATA CACHE there. */
#ifndef __ALT_CACHE_H__
#define __ALT_CACHE_H__
#include "alt_types.h"
#ifdef __cplusplus
extern "C" {
#endif
void alt_dcache_flush(void *start, alt_u32 len);
#ifdef __cplusplus
}
#endif
#endif
