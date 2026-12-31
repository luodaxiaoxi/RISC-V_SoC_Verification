// ============================================================================
// Reset virtual sequence: initial reset + quiet check, then a mid-traffic reset
// while firmware boot/APB activity is in flight; finally wait firmware PASS.
// ============================================================================
class soc_reset_vseq extends soc_smoke_vseq;
  `uvm_object_utils(soc_reset_vseq)

  function new(string name = "soc_reset_vseq");
    super.new(name);
    reset_hold_cycles = 40;
  endfunction

  virtual task check_reset_quiet(string tag);
    repeat (8) @(posedge p_sequencer.cfg.rst_cfg.vif.clk);
    if (p_sequencer.cfg.irq_cfg.vif.timer_irq !== 4'b0)
      `uvm_error("RST_VSEQ", {tag, ": timer_irq is not idle during reset"})
    if (p_sequencer.cfg.axi_cfg.vif.arvalid !== 1'b0)
      `uvm_error("RST_VSEQ", {tag, ": AXI arvalid is not idle during reset"})
  endtask

  virtual task body();
    bit pass;
    int unsigned wait_cycles_left = 50000;

    // 1) initial reset with quiet output check
    fork
      run_reset(reset_hold_cycles);
      check_reset_quiet("initial-reset");
    join

    // 2) let firmware generate traffic (boot reads / timer APB accesses)
    while ((p_sequencer.cfg.state.axi_read_cnt < 5 ||
            p_sequencer.cfg.state.apb_timer_ops < 1) && wait_cycles_left > 0) begin
      wait_cycles(1);
      wait_cycles_left--;
    end
    if (wait_cycles_left == 0)
      `uvm_error("RST_VSEQ", "Timed out waiting for traffic before mid-traffic reset")

    // 3) mid-traffic reset: wait until a transaction is actually in flight,
    //    then assert reset; in-flight AXI/APB transactions are canceled and
    //    model/RAL/completion state is cleared through reset_monitor broadcast.
    wait_cycles_left = 50000;
    while (wait_cycles_left > 0) begin
      wait_cycles(1);
      #1;  // let monitors update pending counters after the clock edge
      if (p_sequencer.cfg.state.pending_apb_txns > 0)
        break;
      wait_cycles_left--;
    end
    if (wait_cycles_left == 0)
      `uvm_error("RST_VSEQ", "Timed out waiting for in-flight traffic before mid-traffic reset")
    fork
      run_reset(12, 0);
      check_reset_quiet("mid-traffic-reset");
    join

    // 4) firmware restarts from ROM and must report PASS again
    wait_fw_done(pass);
    wait_cycles(10);
  endtask
endclass
