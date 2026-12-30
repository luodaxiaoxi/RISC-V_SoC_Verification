// ============================================================================
// Interrupt virtual sequence: reset -> wait firmware PASS -> verify IRQ path
// ============================================================================
class soc_interrupt_vseq extends soc_smoke_vseq;
  `uvm_object_utils(soc_interrupt_vseq)

  function new(string name = "soc_interrupt_vseq");
    super.new(name);
  endfunction

  virtual task body();
    bit pass;
    run_reset(reset_hold_cycles);
    wait_fw_done(pass);
    wait_cycles(10);

    if (p_sequencer.cfg.state.timer_irq_cnt[0] == 0)
      `uvm_error("IRQ_VSEQ", "No timer_irq[0] pulse observed")
    if (p_sequencer.cfg.state.xintc_events == 0)
      `uvm_error("IRQ_VSEQ", "No xx_intc_vld event observed")
    if (p_sequencer.cfg.state.plic_me_cnt == 0)
      `uvm_error("IRQ_VSEQ", "No PLIC machine external interrupt observed")
  endtask
endclass
