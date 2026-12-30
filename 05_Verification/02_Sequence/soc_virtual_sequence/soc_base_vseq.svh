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

  // Wait for crt0 __exit/__fail magic from firmware
  virtual task wait_fw_done(output bit pass, input int unsigned max_cycles = 0);
    int unsigned limit;
    virtual clk_rst_if vif;
    virtual status_if  svif;

    vif  = p_sequencer.cfg.clk_rst_vif;
    svif = p_sequencer.cfg.status_vif;
    limit = (max_cycles == 0) ? p_sequencer.cfg.max_fw_cycles : max_cycles;
    if (svif == null)
      `uvm_fatal("VSEQ", "status_vif is null")
    pass = 1'b0;

    for (int unsigned c = 0; c < limit + 100; c++) begin
      @(posedge vif.clk);
      if (svif.pass_detect) begin
        pass = 1'b1;
        break;
      end
      if (svif.fail_detect) begin
        pass = 1'b0;
        break;
      end
      if (svif.cycle_count > limit) break;
    end

    p_sequencer.cfg.state.mark_fw_done(pass);
    if (pass)
      `uvm_info("VSEQ", $sformatf("Firmware finished: PASS (cycle_count=%0d)", svif.cycle_count), UVM_LOW)
    else
      `uvm_error("VSEQ", $sformatf("Firmware did not pass (cycle_count=%0d pass=%0b fail=%0b)",
                                   svif.cycle_count, svif.pass_detect, svif.fail_detect))
  endtask

  virtual task wait_cycles(int unsigned n);
    repeat (n) @(posedge p_sequencer.cfg.clk_rst_vif.clk);
  endtask
endclass
