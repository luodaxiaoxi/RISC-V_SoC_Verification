// Minimal SoC global definitions
`ifndef SOC_DEFS_VH
`define SOC_DEFS_VH

// Base address of the C910 internal APB space (PLIC/CLINT/SYSIO registers).
// Must match the firmware's PLIC base address.
`ifndef APB_BASE_ADDR
  `define APB_BASE_ADDR 40'hb0000000
`endif

`endif
