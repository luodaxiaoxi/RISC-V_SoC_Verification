// ============================================================================
// Firmware FAIL completion path test (EV-06)
//   Runs firmware scenario 5, which deliberately jumps to crt0 __fail and
//   writes a FAIL completion record to the mailbox. The test verifies that
//   the bounded completion wait ends promptly, reports FAIL (not PASS), and
//   carries the current test_id/epoch/status code.
// ============================================================================
class soc_fw_fail_vseq extends soc_base_vseq;
  `uvm_object_utils(soc_fw_fail_vseq)

  function new(string name = "soc_fw_fail_vseq");
    super.new(name);
  endfunction

  virtual task body();
    int unsigned limit;
    int unsigned cycles = 0;
    virtual clk_rst_if vif;

    vif   = p_sequencer.cfg.rst_cfg.vif;
    limit = p_sequencer.cfg.max_fw_cycles;
    run_reset(20);
    while (cycles < limit && !p_sequencer.cfg.state.fw_done) begin
      @(posedge vif.clk);
      cycles++;
    end
    if (!p_sequencer.cfg.state.fw_done) begin
      `uvm_error("FW_FAIL_VSEQ", $sformatf(
        "FAIL completion timeout after %0d cycles", cycles))
    end else if (p_sequencer.cfg.state.fw_pass) begin
      `uvm_error("FW_FAIL_VSEQ", "Firmware unexpectedly reported PASS in FAIL scenario")
    end else if (p_sequencer.cfg.state.fw_status_code != SOC_COMP_FAIL) begin
      `uvm_error("FW_FAIL_VSEQ", $sformatf(
        "FAIL completion status code=0x%02h expected 0x%02h",
        p_sequencer.cfg.state.fw_status_code, SOC_COMP_FAIL))
    end else begin
      `uvm_info("FW_FAIL_VSEQ", $sformatf(
        "Firmware FAIL completion verified: test_id=%0d epoch=%0d status=0x%02h cycles=%0d",
        p_sequencer.cfg.state.fw_test_id, p_sequencer.cfg.state.fw_epoch,
        p_sequencer.cfg.state.fw_status_code, cycles), UVM_LOW)
    end
    wait_cycles(10);
  endtask
endclass

class soc_fw_fail_test extends soc_base_test;
  `uvm_component_utils(soc_fw_fail_test)

  function new(string name = "soc_fw_fail_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_cfg();
    cfg.expect_axi_activity  = 1'b1;
    cfg.expect_sram_access   = 1'b0;
    cfg.expect_apb_activity  = 1'b0;
    cfg.expect_timer_ops     = 1'b0;
    cfg.expect_fw_pass       = 1'b0;  // FAIL is the expected outcome here
    cfg.expect_fw_completion = 1'b1;
  endfunction

  virtual function soc_base_vseq create_vseq();
    return soc_fw_fail_vseq::type_id::create("vseq");
  endfunction
endclass
