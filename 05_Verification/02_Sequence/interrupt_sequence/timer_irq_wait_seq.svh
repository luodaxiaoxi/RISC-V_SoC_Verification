// ============================================================================
// Virtual sequence: wait for a minimum number of timer interrupts
// (can be reused by interrupt/stress tests to synchronize with hardware)
// ============================================================================
class timer_irq_wait_seq extends soc_base_vseq;
  `uvm_object_utils(timer_irq_wait_seq)

  int unsigned expect_irq_idx  = 0;
  int unsigned expect_count    = 1;
  int unsigned timeout_cycles  = 100000;

  function new(string name = "timer_irq_wait_seq");
    super.new(name);
  endfunction

  virtual task body();
    for (int unsigned c = 0; c < timeout_cycles; c++) begin
      if (p_sequencer.cfg.state.timer_irq_cnt[expect_irq_idx] >= expect_count) begin
        `uvm_info("IRQ_SEQ", $sformatf("timer_irq[%0d] count=%0d reached", expect_irq_idx,
                  p_sequencer.cfg.state.timer_irq_cnt[expect_irq_idx]), UVM_LOW)
        return;
      end
      wait_cycles(1);
    end
    `uvm_error("IRQ_SEQ", $sformatf("Timeout waiting timer_irq[%0d] count>=%0d",
                                    expect_irq_idx, expect_count))
  endtask
endclass
