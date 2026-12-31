// ============================================================================
// Base virtual sequence: common tasks (reset, wait firmware completion)
// ============================================================================
class soc_base_vseq extends uvm_sequence;
  `uvm_object_utils(soc_base_vseq)
  `uvm_declare_p_sequencer(soc_virtual_sequencer)

  function new(string name = "soc_base_vseq");
    super.new(name);
  endfunction

  // Run a reset sequence on the reset agent sequencer
  virtual task run_reset(int unsigned hold_cycles = 20, int unsigned post_cycles = 0);
    soc_reset_seq rseq = soc_reset_seq::type_id::create("rseq");
    rseq.hold_cycles = hold_cycles;
    rseq.post_cycles = post_cycles;
    rseq.start(p_sequencer.reset_sqr);
  endtask

  // Wait for the firmware completion mailbox record via status monitor state
  virtual task wait_fw_done(output bit pass, input int unsigned max_cycles = 0);
    int unsigned limit;
    int unsigned cycles = 0;
    virtual clk_rst_if vif;

    vif   = p_sequencer.cfg.rst_cfg.vif;
    limit = (max_cycles == 0) ? p_sequencer.cfg.max_fw_cycles : max_cycles;
    if (vif == null)
      `uvm_fatal("VSEQ", "clk_rst_vif is null")
    pass = 1'b0;

    while (cycles < limit) begin
      @(posedge vif.clk);
      cycles++;
      if (p_sequencer.cfg.state.fw_done) begin
        pass = p_sequencer.cfg.state.fw_pass;
        break;
      end
    end

    if (!p_sequencer.cfg.state.fw_done) begin
      p_sequencer.cfg.state.mark_fw_done(1'b0);
      pass = 1'b0;
      `uvm_error("VSEQ", $sformatf(
        "Firmware completion timeout after %0d cycles", cycles))
    end else if (pass) begin
      `uvm_info("VSEQ", $sformatf(
        "Firmware finished: PASS (test_id=%0d epoch=%0d cycles=%0d)",
        p_sequencer.cfg.state.fw_test_id, p_sequencer.cfg.state.fw_epoch, cycles), UVM_LOW)
    end else begin
      `uvm_error("VSEQ", $sformatf(
        "Firmware reported FAIL completion (test_id=%0d epoch=%0d cycles=%0d)",
        p_sequencer.cfg.state.fw_test_id, p_sequencer.cfg.state.fw_epoch, cycles))
    end
  endtask

  virtual task wait_cycles(int unsigned n);
    repeat (n) @(posedge p_sequencer.cfg.rst_cfg.vif.clk);
  endtask
endclass
