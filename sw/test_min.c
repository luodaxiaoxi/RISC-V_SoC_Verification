// Minimal SoC bring-up / parameterized scenario firmware (EV-06)
//   Runtime scenario/seed/test_id are read from the completion mailbox
//   configuration register (APB PS3 0x1001_6000):
//     +0x04 CFG : {test_id[31:24], epoch[23:16], scenario[15:8], 8'hA5}
//     +0x08 SEED: 32-bit scenario seed
//   Completion record is written to +0x00 by crt0 __exit/__fail; the hardware
//   does not rely on arbitrary WB data matching a magic value anymore.
//
// Scenarios:
//   0: full bring-up (SRAM + timer polling + timer interrupt)
//   1: memory only
//   2: timer polling only
//   3: timer interrupt/PLIC path only
//   4: AXI error-region negative test (expected SLVERR handled by load-fault)
//   5: deliberate FAIL path (completion mailbox FAIL record)
#include <stdint.h>

// ---------------------------------------------------------------------------
// Completion mailbox (APB PS3)
// ---------------------------------------------------------------------------
#define MAILBOX_BASE      0x10016000UL
#define MAILBOX_CFG       (*(volatile uint32_t *)(MAILBOX_BASE + 0x04))
#define MAILBOX_SEED      (*(volatile uint32_t *)(MAILBOX_BASE + 0x08))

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
#define PLIC_PENDING      (*(volatile uint32_t *)(PLIC_BASE + 0x1000))
#define PLIC_ENABLE       (*(volatile uint32_t *)(PLIC_BASE + 0x2000))
#define PLIC_THRESHOLD    (*(volatile uint32_t *)(PLIC_BASE + 0x200000))
#define PLIC_CLAIM        (*(volatile uint32_t *)(PLIC_BASE + 0x200004))

// timer_irq[0] -> xx_intc_vld[2] -> pad_plic_int_vld[2] -> PLIC source 18
#define TIMER1_IRQ_ID     18

#define SRAM_TEST_ADDR    0x00080000UL
#define ERR_TEST_ADDR     0x20000000UL

volatile uint32_t irq_flag = 0;
volatile uint32_t irq_id   = 0;
volatile uint32_t irq_count = 0;
volatile uint32_t irq_ids[8];
volatile uint32_t bus_err_seen = 0;
volatile uint32_t recovery_pc = 0;

static void fail(void)
{
  asm volatile("la t0, __fail\n\t"
               "jr t0\n\t" ::: "t0");
  while (1) {}
}

static void patch_vector(unsigned int idx, void (*handler)(void))
{
  uintptr_t base;
  volatile unsigned int *slot;
  asm volatile("la %[addr], vector_table\n\t" : [addr]"=r"(base));
  slot = (volatile unsigned int *)(base + idx * 8);
  *slot = ((unsigned int)(uintptr_t)handler) + 4;
}

__attribute__((interrupt("machine"))) void timer1_irq_handler(void)
{
  uint32_t id = PLIC_CLAIM;
  uint32_t dummy;

  dummy = TIMER1_CLEAR;
  (void)dummy;
  TIMER1_CTRL = 0;

  PLIC_CLAIM = id;
  irq_id   = id;
  irq_flag = 1;
}

// Generic timer-source handler for PLIC sources 18..21 (timer channels 0..3)
__attribute__((interrupt("machine"))) void plic_timer_irq_handler(void)
{
  uint32_t id = PLIC_CLAIM;
  if (id >= 18 && id <= 21) {
    uint32_t ch = id - 18;
    volatile uint32_t *chb = (volatile uint32_t *)(TIMER_BASE + 0x14UL * ch);
    (void)chb[3];                 // CLEAR @+0x0c clears raw pending
    chb[2] = 0;                   // CTRL @+0x08 disable channel
    if (irq_count < 8)
      irq_ids[irq_count] = id;
    irq_count++;
  } else {
    irq_id = id;                  // record unexpected source id (no calls)
  }
  PLIC_CLAIM = id;                // complete claimed source
  irq_flag = 1;
}

__attribute__((naked, aligned(4))) void load_fault_handler(void)
{
  asm volatile(
    "addi sp, sp, -16\n\t"
    "sd t0, 0(sp)\n\t"
    "sd t1, 8(sp)\n\t"
    "la t0, bus_err_seen\n\t"
    "li t1, 1\n\t"
    "sw t1, 0(t0)\n\t"
    // C910 delivers AXI SLVERR as an asynchronous load bus-error exception
    // whose EPC is the current retire PC, not necessarily the faulting load.
    // Resume at the recovery label recorded before the faulting access.
    "la t0, recovery_pc\n\t"
    "lw t0, 0(t0)\n\t"
    "csrw mepc, t0\n\t"
    "ld t0, 0(sp)\n\t"
    "ld t1, 8(sp)\n\t"
    "addi sp, sp, 16\n\t"
    "mret\n\t"
  );
}

static void test_memory(uint32_t seed)
{
  volatile uint32_t *p = (volatile uint32_t *)SRAM_TEST_ADDR;
  volatile uint32_t *q = (volatile uint32_t *)(SRAM_TEST_ADDR + 4);
  uint32_t pat1 = 0xdeadbeefUL ^ seed;
  uint32_t pat2 = 0x12345678UL ^ (seed << 8);

  // Disable D-cache for uncached SRAM store/read-back path
  asm volatile("csrci mhcr, 0x2\n\tfence iorw,iorw\n\t" ::: "memory");
  *p = pat1;
  if (*p != pat1) fail();
  *q = pat2;
  if (*q != pat2) fail();
  // Ordinary data equal to the old WB magic must not end the simulation.
  *p = 0x44333222UL;
  if (*p != 0x44333222UL) fail();
  *p = 0x82348720UL;
  if (*p != 0x82348720UL) fail();
  asm volatile("fence iorw,iorw\n\tcsrsi mhcr, 0x2\n\t" ::: "memory");
}

static void test_timer_poll(uint32_t seed)
{
  volatile uint32_t i;
  uint32_t v1;
  uint32_t load = 200 + (seed & 0x1f);

  TIMER1_CTRL = 0;
  (void)TIMER1_CLEAR;
  TIMER1_LOAD = load;
  TIMER1_CTRL = 0x7;            // enable | reload mode | int_mask

  v1 = TIMER1_CUR;
  for (i = 0; i < 100000 && TIMER1_CUR == v1; i++);
  if (TIMER1_CUR == v1) fail();

  for (i = 0; i < 100000 && (TIMER_RAW_STATUS & 0x1) == 0; i++);
  if ((TIMER_RAW_STATUS & 0x1) == 0) fail();

  (void)TIMER_CLEAR_ALL;
  TIMER1_CTRL = 0;
}

static void test_timer_irq(uint32_t seed)
{
  volatile uint32_t i;
  uint32_t load = 300 + (seed & 0x1f);

  patch_vector(27, (void (*)(void))timer1_irq_handler);

  PLIC_PRIO(TIMER1_IRQ_ID) = 0x1f;
  PLIC_ENABLE |= (1UL << TIMER1_IRQ_ID);
  PLIC_THRESHOLD = 0;

  irq_flag = 0;
  irq_id   = 0;

  asm volatile("csrsi mstatus, 0x8\n\t" ::: "memory");      // MIE
  asm volatile("li t0, 0x800\n\t"
               "csrs mie, t0\n\t" ::: "t0", "memory");        // MEIE

  TIMER1_LOAD = load;
  TIMER1_CTRL = 0x3;            // enable | reload mode | interrupt allowed

  for (i = 0; i < 100000 && irq_flag == 0; i++);
  if (irq_flag == 0) fail();
  if (irq_id != TIMER1_IRQ_ID) fail();

  TIMER1_CTRL = 0;
  asm volatile("csrci mstatus, 0x8\n\t" ::: "memory");
}

static void test_plic_all_sources(void)
{
  volatile uint32_t i;
  volatile uint32_t *chb;
  const uint32_t src_mask = 0xFUL << 18;    // timer sources 18..21
  const uint32_t irq_lo_mask = 0x3UL << 19; // sources 19,20

  patch_vector(27, (void (*)(void))plic_timer_irq_handler);

  // Disable/clear all timer-source PLIC state and set distinct priorities
  PLIC_ENABLE &= ~src_mask;
  PLIC_THRESHOLD = 0;
  for (i = 0; i < 4; i++)
    PLIC_PRIO(18 + i) = i + 1;              // prio 1,2,3,4
  PLIC_ENABLE |= src_mask;

  asm volatile("csrsi mstatus, 0x8\n\t" ::: "memory");
  asm volatile("li t0, 0x800\n\t"
               "csrs mie, t0\n\t" ::: "t0", "memory");

  // ---------------- Phase A: threshold mask + pending + priority order ----
  PLIC_THRESHOLD = 5;                       // above every source priority 1..4
  irq_count = 0;
  for (i = 0; i < 8; i++) irq_ids[i] = 0;
  for (i = 0; i < 4; i++) {
    chb = (volatile uint32_t *)(TIMER_BASE + 0x14UL * i);
    chb[2] = 0;
    (void)chb[3];
  }
  for (i = 0; i < 4; i++) {
    chb = (volatile uint32_t *)(TIMER_BASE + 0x14UL * i);
    chb[0] = 60 + i * 10;                   // expire at 60/70/80/90 cycles
  }
  for (i = 0; i < 4; i++) {
    chb = (volatile uint32_t *)(TIMER_BASE + 0x14UL * i);
    chb[2] = 0x3;                           // enable | mode1 | int allowed
  }
  asm volatile("fence iorw,iorw\n\t" ::: "memory");

  // All four sources must become pending while threshold masks delivery
  for (i = 0; i < 100000 && (PLIC_PENDING & src_mask) != src_mask; i++)
    asm volatile("" ::: "memory");
  if ((PLIC_PENDING & src_mask) != src_mask) fail();
  if (irq_count != 0) fail();

  // Lower threshold: all four pending sources claim/complete in priority order
  PLIC_THRESHOLD = 0;
  for (i = 0; i < 100000 && irq_count < 4; i++)
    asm volatile("" ::: "memory");
  if (irq_count != 4) fail();
  if (PLIC_PENDING & src_mask) fail();
  if (irq_ids[0] != 21 || irq_ids[1] != 20 ||
      irq_ids[2] != 19 || irq_ids[3] != 18) fail();

  // ---------------- Phase B: enable mask + pending retention + later claim -
  PLIC_ENABLE &= ~src_mask;
  PLIC_ENABLE |= (1UL << 18) | (1UL << 21); // enable src 18 & 21 only
  PLIC_THRESHOLD = 0;
  irq_count = 0;
  for (i = 0; i < 8; i++) irq_ids[i] = 0;
  for (i = 0; i < 4; i++) {
    chb = (volatile uint32_t *)(TIMER_BASE + 0x14UL * i);
    chb[2] = 0;
    (void)chb[3];
  }
  for (i = 0; i < 4; i++) {
    chb = (volatile uint32_t *)(TIMER_BASE + 0x14UL * i);
    chb[0] = 40 + i * 10;                   // expire at 40/50/60/70 cycles
  }
  for (i = 0; i < 4; i++) {
    chb = (volatile uint32_t *)(TIMER_BASE + 0x14UL * i);
    chb[2] = 0x3;
  }
  asm volatile("fence iorw,iorw\n\t" ::: "memory");

  for (i = 0; i < 100000 && irq_count < 2; i++)
    asm volatile("" ::: "memory");
  if (irq_count != 2) fail();
  if (!((irq_ids[0] == 18 && irq_ids[1] == 21) ||
        (irq_ids[0] == 21 && irq_ids[1] == 18))) fail();
  // Disabled sources 19,20 must remain pending without being claimed
  for (i = 0; i < 100000 && (PLIC_PENDING & irq_lo_mask) != irq_lo_mask; i++)
    asm volatile("" ::: "memory");
  if ((PLIC_PENDING & irq_lo_mask) != irq_lo_mask) fail();
  for (i = 0; i < 200; i++) asm volatile("" ::: "memory");
  if (irq_count != 2) fail();

  // Enable the two pending sources; they must now claim/complete in order
  PLIC_ENABLE |= irq_lo_mask;
  for (i = 0; i < 100000 && irq_count < 4; i++)
    asm volatile("" ::: "memory");
  if (irq_count != 4) fail();
  if (PLIC_PENDING & src_mask) fail();
  if (irq_ids[2] != 20 || irq_ids[3] != 19) fail();

  // Clean up timer/PLIC state and CPU interrupt enables
  PLIC_ENABLE &= ~src_mask;
  PLIC_THRESHOLD = 0;
  for (i = 0; i < 4; i++) {
    chb = (volatile uint32_t *)(TIMER_BASE + 0x14UL * i);
    chb[2] = 0;
    (void)chb[3];
  }
  asm volatile("csrci mstatus, 0x8\n\t" ::: "memory");
}

static uint32_t rng_next(uint32_t *state)
{
  uint32_t x = *state;
  x ^= x << 13;
  x ^= x >> 17;
  x ^= x << 5;
  if (x == 0) x = 0x1u;
  *state = x;
  return x;
}

static void test_randomized(uint32_t seed)
{
  volatile uint32_t i;
  uint32_t rng = seed ? seed : 0x13579bdfu;
  volatile uint32_t *chb;

  // A) Seeded legal SRAM accesses with byte/halfword/word/doubleword sizes;
  //    D-cache is disabled so stores/loads reach AXI and the memory model.
  asm volatile("csrci mhcr, 0x2\n\tfence iorw,iorw\n\t" ::: "memory");
  for (i = 0; i < 12; i++) {
    uint32_t r = rng_next(&rng);
    uint32_t kind = r % 4;
    uint32_t base = 0x00080100u + ((r >> 8) & 0x0ff0u);
    if (kind == 0) {
      volatile uint8_t *p = (volatile uint8_t *)(base + ((r >> 16) & 0xffu));
      uint8_t v = (uint8_t)(rng_next(&rng) & 0xffu);
      *p = v;
      if (*p != v) fail();
    } else if (kind == 1) {
      volatile uint16_t *p = (volatile uint16_t *)(base + ((r >> 16) & 0xfeu));
      uint16_t v = (uint16_t)(rng_next(&rng) & 0xffffu);
      *p = v;
      if (*p != v) fail();
    } else if (kind == 2) {
      volatile uint32_t *p = (volatile uint32_t *)(base + ((r >> 16) & 0xfcu));
      uint32_t v = rng_next(&rng);
      *p = v;
      if (*p != v) fail();
    } else {
      volatile uint64_t *p = (volatile uint64_t *)
        ((base & ~7u) + ((r >> 16) & 0xf8u));
      uint64_t v = ((uint64_t)rng_next(&rng) << 32) | rng_next(&rng);
      *p = v;
      if (*p != v) fail();
    }
  }
  asm volatile("fence iorw,iorw\n\tcsrsi mhcr, 0x2\n\t" ::: "memory");

  // B) Seeded 4-channel Timer configuration, mask mode, poll, clear/delay.
  for (i = 0; i < 8; i++) {
    uint32_t r = rng_next(&rng);
    uint32_t ch = r & 3u;
    uint32_t mode = (r >> 2) & 1u;
    uint32_t mask = (r >> 3) & 1u;
    uint32_t load = 24u + ((r >> 8) & 0x3fu);
    uint32_t delay = 1u + ((r >> 16) & 0x0fu);
    uint32_t raw_bit = 1u << ch;
    uint32_t ctrl = 0x1u | (mode << 1) | (mask << 2);
    uint32_t j;

    chb = (volatile uint32_t *)(TIMER_BASE + 0x14UL * ch);
    chb[2] = 0;
    (void)chb[3];                         // CLEAR channel raw
    chb[0] = load;
    chb[2] = ctrl;
    if (mode) {
      for (j = 0; j < 100000 && (TIMER_RAW_STATUS & raw_bit) == 0; j++)
        asm volatile("" ::: "memory");
      if ((TIMER_RAW_STATUS & raw_bit) == 0) fail();
      // STATUS = raw && !mask (stable while raw pending)
      if ((chb[4] & 1u) != (mask ? 0u : 1u)) fail();
      for (j = 0; j < delay * 3u; j++) asm volatile("" ::: "memory");
      (void)chb[1];
      if ((r & 0x100u) != 0) (void)TIMER_CLEAR_ALL;
      else (void)chb[3];
    } else {
      // mode0 reloads 0xffffffff; verify counter decrements from max and no
      // raw interrupt is produced for this short legal delay window.
      uint32_t c0 = chb[1];
      for (j = 0; j < 100000 && chb[1] == c0; j++)
        asm volatile("" ::: "memory");
      if (chb[1] == c0) fail();
      if ((chb[4] & 1u) != 0) fail();
      for (j = 0; j < delay * 3u; j++) asm volatile("" ::: "memory");
    }
    chb[2] = 0;
    for (j = 0; j < 16; j++) asm volatile("" ::: "memory");
  }
  // Leave all timer channels disabled/cleared
  for (i = 0; i < 4; i++) {
    chb = (volatile uint32_t *)(TIMER_BASE + 0x14UL * i);
    chb[2] = 0;
    (void)chb[3];
  }
}

static void test_error_response(void)
{
  volatile uint32_t i;

  // C910 BIU maps AXI SLVERR to asynchronous load bus error (mcause=5).
  patch_vector(5, (void (*)(void))load_fault_handler);
  bus_err_seen = 0;
  asm volatile(
    "la t0, 1f\n\t"
    "la t1, recovery_pc\n\t"
    "sw t0, 0(t1)\n\t"
    "lw t2, 0(%[err])\n\t"
    "1:\n\t"
    : : [err]"r"(ERR_TEST_ADDR) : "t0", "t1", "t2", "memory");
  for (i = 0; i < 100000 && bus_err_seen == 0; i++)
    asm volatile("" ::: "memory");
  if (bus_err_seen != 1) fail();
}

int main(void)
{
  uint32_t cfg;
  uint32_t scenario;
  uint32_t seed;

  cfg = MAILBOX_CFG;
  if ((cfg & 0xff) != 0xA5) fail();
  scenario = (cfg >> 8) & 0xff;
  seed = MAILBOX_SEED;

  switch (scenario) {
    case 0:
      test_memory(seed);
      test_timer_poll(seed);
      test_timer_irq(seed);
      break;
    case 1:
      test_memory(seed);
      break;
    case 2:
      test_timer_poll(seed);
      break;
    case 3:
      test_timer_irq(seed);
      break;
    case 4:
      test_error_response();
      break;
    case 5:
      fail();
      break;
    case 6:
      test_plic_all_sources();
      break;
    case 7:
      test_randomized(seed);
      break;
    default:
      fail();
      break;
  }

  return 0;                     // return to crt0 __exit -> mail box PASS
}
