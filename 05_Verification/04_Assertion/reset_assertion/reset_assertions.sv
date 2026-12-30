// ============================================================================
// Reset assertions
// ============================================================================
`timescale 1ns/100ps

module reset_assertions(
  input logic        clk,
  input logic        rst_n,
  input logic [3:0]  timer_irq,
  input logic [39:0] xx_intc_vld,
  input logic        arvalid,
  input logic        awvalid
);
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  default clocking cb @(posedge clk); endclocking

  // While reset is held, timer interrupt outputs must be idle
  property p_rst_timer_idle;
    (!rst_n)[*2] |-> (timer_irq == 4'b0);
  endproperty
  a_rst_timer_idle: assert property (p_rst_timer_idle)
    else `uvm_error("RST_SVA", "timer_irq active during reset")

  property p_rst_xintc_idle;
    (!rst_n)[*2] |-> (xx_intc_vld[5:2] == 4'b0);
  endproperty
  a_rst_xintc_idle: assert property (p_rst_xintc_idle)
    else `uvm_error("RST_SVA", "xx_intc_vld active during reset")

  // After reset release, AXI valids must be known (not X/Z) within 4 cycles
  property p_rst_release_known;
    $rose(rst_n) |-> ##4 !$isunknown({arvalid, awvalid});
  endproperty
  a_rst_release_known: assert property (p_rst_release_known)
    else `uvm_error("RST_SVA", "AXI valid unknown after reset release")

endmodule
