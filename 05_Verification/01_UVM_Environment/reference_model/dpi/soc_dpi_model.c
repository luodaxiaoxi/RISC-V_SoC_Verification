// ============================================================================
// DPI-C reference model helpers for the minimal C910 SoC
// Compiled into VCS simulation via DPI-C (see compile.sh)
// ============================================================================
#include <stdint.h>
#include "svdpi.h"

// Classify an AXI/APB address into a SoC region:
//   0 = ROM, 1 = SRAM, 2 = APB, 3 = ERR, 4 = OTHER
int dpi_soc_addr_region(unsigned long long addr)
{
    if (addr <= 0x0000000000003ffffULL) return 0;
    if (addr >= 0x0000000000040000ULL && addr <= 0x000000000fffffffULL) return 1;
    if (addr >= 0x0000000010000000ULL && addr <= 0x000000001fffffffULL) return 2;
    if (addr >= 0x0000000020000000ULL) return 3;
    return 4;
}

// PLIC source ID of a timer irq (irq_concentrator maps timer_irq[i] to
// xx_intc_vld[2+i] -> pad_plic_int_vld[2+i] -> PLIC source 16+2+i = 18+i)
int dpi_soc_plic_irq_id(int timer_idx)
{
    if (timer_idx < 0 || timer_idx > 3) return -1;
    return 18 + timer_idx;
}
