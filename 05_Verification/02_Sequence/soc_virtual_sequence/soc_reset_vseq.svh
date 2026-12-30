// ============================================================================
// Reset virtual sequence: longer reset assertion then wait firmware PASS
// ============================================================================
class soc_reset_vseq extends soc_smoke_vseq;
  `uvm_object_utils(soc_reset_vseq)

  function new(string name = "soc_reset_vseq");
    super.new(name);
    reset_hold_cycles = 40;
  endfunction

  virtual task body();
    bit pass;
    // check SoC is quiet while reset is asserted
    fork
      begin
        run_reset(reset_hold_cycles);
      end
      begin
        repeat (8) @(posedge p_sequencer.cfg.clk_rst_vif.clk);
        if (p_sequencer.cfg.irq_vif.timer_irq !== 4'b0)
          `uvm_error("RST_VSEQ", "timer_irq is not idle during reset")
        if (p_sequencer.cfg.axi_vif.arvalid !== 1'b0)
          `uvm_error("RST_VSEQ", "AXI arvalid is not idle during reset")
      end
    join
    wait_fw_done(pass);
    wait_cycles(10);
  endtask
endclass
