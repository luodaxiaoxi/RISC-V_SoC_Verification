// Interrupt concentrator: maps peripheral interrupts into the 40-bit
// external interrupt vector of cpu_sub_system_axi (xx_intc_vld).
// Keeps the same bit positions as the T-Head smart demo:
//   xx_intc_vld[5:2] = timer_irq[3:0]
// With C910's PLIC mapping (pad_plic_int_vld[i] -> PLIC source 16+i),
// timer_irq[0..3] correspond to PLIC source IDs 18..21.
module irq_concentrator(
  input  wire [3:0]  timer_irq,
  output wire [39:0] xx_intc_vld
);

  // {21'b0, stim[3:0], gpio[7:0], 1'b0, timer[3:0], 1'b0, uart}
  assign xx_intc_vld = {21'b0, 4'b0, 8'b0, 1'b0, timer_irq[3:0], 1'b0, 1'b0};

endmodule
