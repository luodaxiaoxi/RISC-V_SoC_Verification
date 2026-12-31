// ============================================================================
// SoC verification global definitions (included inside soc_uvm_pkg)
// ============================================================================
`ifndef SOC_DEFS_SVH
`define SOC_DEFS_SVH

// Address map (must match 04_RTL/soc_top/soc_top.v & axi_interconnect128.v)
localparam bit [39:0] SOC_ROM_BASE   = 40'h0000_0000;
localparam bit [39:0] SOC_ROM_END    = 40'h0003_ffff;
localparam bit [39:0] SOC_SRAM_BASE  = 40'h0004_0000;
localparam bit [39:0] SOC_SRAM_END   = 40'h0fff_ffff;
localparam bit [39:0] SOC_APB_BASE   = 40'h1000_0000;
localparam bit [39:0] SOC_APB_END    = 40'h1fff_ffff;
localparam bit [39:0] SOC_ERR_BASE   = 40'h2000_0000;
localparam bit [39:0] SOC_ERR_END    = 40'hff_ffff_ffff;

localparam bit [39:0] SOC_TIMER_BASE = 40'h1001_1000;
localparam bit [39:0] SOC_TIMER_END  = 40'h1001_1fff;

// Firmware completion mailbox (APB PS3, 04_RTL/peripheral/soc_mailbox.v)
localparam bit [39:0] SOC_MAILBOX_BASE = 40'h1001_6000;
localparam int SOC_MAILBOX_COMPLETION_OFF = 'h00;
localparam int SOC_MAILBOX_CFG_OFF        = 'h04;
localparam int SOC_MAILBOX_SEED_OFF       = 'h08;
localparam bit [3:0] SOC_COMP_MAGIC   = 4'hC;
localparam bit [3:0] SOC_COMP_VERSION = 4'h1;
localparam bit [7:0] SOC_COMP_PASS    = 8'h5A;
localparam bit [7:0] SOC_COMP_FAIL    = 8'hA5;

function automatic bit [31:0] soc_make_completion(bit pass, bit [7:0] test_id,
                                                  bit [7:0] epoch);
  return {SOC_COMP_MAGIC, test_id, epoch,
          (pass ? SOC_COMP_PASS : SOC_COMP_FAIL), SOC_COMP_VERSION};
endfunction

// crt0.s exit/fail magic values written to C910 writeback data
localparam bit [63:0] SOC_PASS_MAGIC = 64'h0000_0004_4433_3222;
localparam bit [63:0] SOC_FAIL_MAGIC = 64'h0000_0023_8234_8720;

// Timer register offsets (word aligned)
localparam int TIMER1_LOAD_OFF   = 'h00;
localparam int TIMER1_CUR_OFF    = 'h04;
localparam int TIMER1_CTRL_OFF   = 'h08;
localparam int TIMER1_CLEAR_OFF  = 'h0c;
localparam int TIMER1_STATUS_OFF = 'h10;
localparam int TIMER_RAW_ALL_OFF = 'hA8;
localparam int TIMER_CLR_ALL_OFF = 'hA4;

// PLIC source ID of timer1 irq (irq_concentrator: xx_intc_vld[2] -> PLIC src 18)
localparam int TIMER1_PLIC_IRQ_ID = 18;

typedef enum int {
  SOC_REGION_ROM   = 0,
  SOC_REGION_SRAM  = 1,
  SOC_REGION_APB   = 2,
  SOC_REGION_ERR   = 3,
  SOC_REGION_OTHER = 4
} soc_region_e;

function automatic soc_region_e soc_addr_region(bit [39:0] addr);
  if (addr <= SOC_ROM_END)                       return SOC_REGION_ROM;
  else if (addr >= SOC_SRAM_BASE && addr <= SOC_SRAM_END) return SOC_REGION_SRAM;
  else if (addr >= SOC_APB_BASE  && addr <= SOC_APB_END)  return SOC_REGION_APB;
  else if (addr >= SOC_ERR_BASE  && addr <= SOC_ERR_END)  return SOC_REGION_ERR;
  else                                           return SOC_REGION_OTHER;
endfunction

`endif
