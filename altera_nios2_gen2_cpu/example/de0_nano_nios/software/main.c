/* =============================================================================
 * main.c - board check for the Nios II test system on the DE0-Nano.
 *
 * Shows that the processor this component generates executes code on the
 * board. It prints over the JTAG UART, so the result can be read on the host:
 *
 *   - the system ID read back from the hardware, against the value in system.h
 *   - a multiplication, a division and a remainder
 *   - a pattern written to memory and read back through the data cache
 *   - the timer interrupt: how many 1 ms ticks arrive in a 200 ms delay
 *
 * and then it counts on the eight LEDs, about ten steps a second.
 *
 * Built by ../build.sh sw against the HAL, whose processor support (crt0.S,
 * the exception and interrupt entry code) comes from this component's
 * altera_nios2_gen2/HAL/.
 * ============================================================================= */
#include <stdio.h>
#include <unistd.h>
#include "system.h"
#include "sys/alt_alarm.h"
#include "sys/alt_cache.h"
#include "altera_avalon_pio_regs.h"
#include "altera_avalon_sysid_qsys_regs.h"

#define WORDS 1024

static volatile unsigned mem[WORDS];

int main(void)
{
    unsigned id = IORD_ALTERA_AVALON_SYSID_QSYS_ID(SYSID_BASE);
    unsigned i, sum = 0, bad = 0, t0;
    /* volatile, so the compiler leaves the arithmetic to the processor */
    volatile unsigned a = 123456789u, b = 1000u;

    printf("Nios II on the DE0-Nano: hello\n");
    printf("sysid 0x%08x %s\n", id, id == SYSID_ID ? "ok" : "MISMATCH");
    printf("mul %u div %u rem %u\n", a * b, a / b, a % b);

    for (i = 0; i < WORDS; i++)
        mem[i] = i * 2654435761u;
    alt_dcache_flush_all();
    for (i = 0; i < WORDS; i++) {
        if (mem[i] != i * 2654435761u)
            bad++;
        sum += mem[i];
    }
    printf("ram check: %u bad words, sum 0x%08x\n", bad, sum);

    t0 = alt_nticks();
    usleep(200000);
    printf("timer: %u ticks in 200 ms at %u ticks/s\n",
           (unsigned)(alt_nticks() - t0), (unsigned)alt_ticks_per_second());

    printf("counting on the LEDs\n");
    for (i = 0; ; i++) {
        IOWR_ALTERA_AVALON_PIO_DATA(PIO_LED_BASE, i & 0xff);
        if ((i & 0x1f) == 0)
            printf("led %u\n", i & 0xff);
        usleep(100000);
    }
    return 0;
}
