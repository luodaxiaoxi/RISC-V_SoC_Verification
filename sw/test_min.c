// Minimal SoC bring-up test
//   1. SRAM read/write check
//   2. APB timer polling check (via AXI -> AHB -> APB bridge)
//   3. APB timer interrupt -> PLIC -> CPU machine external interrupt
//
// Pass/fail is signalled through crt0.s: normal return from main() jumps to
// __exit (writeback data 0x444333222, TB reports PASS); fail() jumps to __fail
// (writeback data 0x2382348720, TB reports FAIL).
#include <stdint.h>

// ---------------------------------------------------------------------------
// APB timer @ 0x1001_1000 (4 channels, see 04_RTL/peripheral/timer.v)
// ---------------------------------------------------------------------------
#define TIMER_BASE        0x10011000UL
#define TIMER1_LOAD       (*(volatile uint32_t *)(TIMER_BASE + 0x00))
#define TIMER1_CUR        (*(volatile uint32_t *)(TIMER_BASE + 0x04))
#define TIMER1_CTRL       (*(volatile uint32_t *)(TIMER_BASE + 0x08))
#define TIMER1_CLEAR      (*(volatile uint32_t *)(TIMER_BASE + 0x0c))
#define TIMER1_STATUS     (*(volatile uint32_t *)(TIMER_BASE + 0x10))
#define TIMER_RAW_STATUS  (*(volatile uint32_t *)(TIMER_BASE + 0xa8))
#define TIMER_CLEAR_ALL   (*(volatile uint32_t *)(TIMER_BASE + 0xa4))

// ---------------------------------------------------------------------------
// PLIC (inside C910, base = APB_BASE_ADDR = 0xb000_0000)
// ---------------------------------------------------------------------------
#define PLIC_BASE         0xb0000000UL
#define PLIC_PRIO(n)      (*(volatile uint32_t *)(PLIC_BASE + 4UL * (n)))
#define PLIC_ENABLE       (*(volatile uint32_t *)(PLIC_BASE + 0x2000))
#define PLIC_THRESHOLD    (*(volatile uint32_t *)(PLIC_BASE + 0x200000))
#define PLIC_CLAIM        (*(volatile uint32_t *)(PLIC_BASE + 0x200004))

// timer_irq[0] -> xx_intc_vld[2] -> pad_plic_int_vld[2] -> PLIC source 18
#define TIMER1_IRQ_ID     18

#define SRAM_TEST_ADDR    0x00080000UL

volatile uint32_t irq_flag = 0;
volatile uint32_t irq_id   = 0;

static void fail(void)
{
  asm volatile("la t0, __fail\n\t"
               "jr t0\n\t" ::: "t0");
  while (1) {}
}

__attribute__((interrupt("machine"))) void timer1_irq_handler(void)
{
  uint32_t id = PLIC_CLAIM;
  uint32_t dummy;

  // clear timer1 raw interrupt status while timer is still enabled
  dummy = TIMER1_CLEAR;
  (void)dummy;
  TIMER1_CTRL = 0;

  PLIC_CLAIM = id;
  irq_id   = id;
  irq_flag = 1;
}

int main(void)
{
  volatile uint32_t *p = (volatile uint32_t *)SRAM_TEST_ADDR;
  volatile uint32_t i;
  uint32_t v1;

  // -------------------------------------------------------------------------
  // 1. SRAM read/write test (data section lives at 0x40000 in SRAM)
  // -------------------------------------------------------------------------
  *p = 0xdeadbeefUL;
  if (*p != 0xdeadbeefUL) fail();
  *p = 0x12345678UL;
  if (*p != 0x12345678UL) fail();

  // -------------------------------------------------------------------------
  // 2. Timer polling test (interrupt masked by ctrl bit2)
  // -------------------------------------------------------------------------
  TIMER1_CTRL = 0;
  (void)TIMER1_CLEAR;
  TIMER1_LOAD = 200;
  TIMER1_CTRL = 0x7;            // enable | reload mode | int_mask

  v1 = TIMER1_CUR;
  for (i = 0; i < 100000 && TIMER1_CUR == v1; i++);
  if (TIMER1_CUR == v1) fail(); // counter never counted down

  for (i = 0; i < 100000 && (TIMER_RAW_STATUS & 0x1) == 0; i++);
  if ((TIMER_RAW_STATUS & 0x1) == 0) fail(); // interrupt status never set

  (void)TIMER_CLEAR_ALL;
  TIMER1_CTRL = 0;

  // -------------------------------------------------------------------------
  // 3. Timer interrupt through PLIC -> C910 machine external interrupt
  // -------------------------------------------------------------------------
  // patch vector table entry for machine external interrupt (index 27)
  {
    uintptr_t vt_addr;
    volatile unsigned int *vt;
    asm volatile("la %[addr], vector_table+128\n\t" : [addr]"=r"(vt_addr));
    vt = (volatile unsigned int *)vt_addr;
    vt[22] = ((unsigned int)(uintptr_t)&timer1_irq_handler) + 4;
  }

  PLIC_PRIO(TIMER1_IRQ_ID) = 0x1f;
  PLIC_ENABLE |= (1UL << TIMER1_IRQ_ID);
  PLIC_THRESHOLD = 0;

  irq_flag = 0;
  irq_id   = 0;

  asm volatile("csrsi mstatus, 0x8\n\t" ::: "memory");      // MIE
  asm volatile("li t0, 0x800\n\t"
               "csrs mie, t0\n\t" ::: "t0", "memory");        // MEIE

  TIMER1_LOAD = 300;
  TIMER1_CTRL = 0x3;            // enable | reload mode | interrupt allowed

  for (i = 0; i < 100000 && irq_flag == 0; i++);
  if (irq_flag == 0) fail();
  if (irq_id != TIMER1_IRQ_ID) fail();

  TIMER1_CTRL = 0;
  asm volatile("csrci mstatus, 0x8\n\t" ::: "memory");

  return 0;                     // return to crt0 __exit -> PASS
}
