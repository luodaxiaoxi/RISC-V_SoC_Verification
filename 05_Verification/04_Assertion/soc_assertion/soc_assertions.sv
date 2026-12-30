// ============================================================================
// SoC-level integration assertions
// ============================================================================
`timescale 1ns/100ps

module soc_assertions(
  input logic        clk,
  input logic        rst_n,
  input logic [3:0]  timer_irq,
  input logic [39:0] xx_intc_vld,
  input logic        plic_core0_me_int
);
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  default clocking cb @(posedge clk); endclocking
  default disable iff (!rst_n);

  // irq_concentrator mapping: xx_intc_vld[5:2] == timer_irq, all other bits 0
  a_xintc_map: assert property (
      (xx_intc_vld[5:2] == timer_irq) &&
      (xx_intc_vld[39:6] == '0) &&
      (xx_intc_vld[1:0] == 2'b00))
    else `uvm_error("SOC_SVA", $sformatf("xx_intc_vld mapping mismatch: xx_intc_vld=0x%010h timer_irq=0x%0h",
                                         xx_intc_vld, timer_irq))

  // timer1 interrupt must eventually reach the CPU via PLIC
  property p_timer0_to_plic;
    $rose(timer_irq[0]) |-> ##[0:100] plic_core0_me_int;
  endproperty
  a_timer0_to_plic: assert property (p_timer0_to_plic)
    else `uvm_error("SOC_SVA", "timer_irq[0] did not propagate to PLIC machine external interrupt")

endmodule
