// ============================================================================
// Nightly randomized test (EV-06/EV-12): firmware scenario 7 uses SW_SEED to
// generate legal byte/halfword/word/doubleword uncached SRAM traffic and
// randomized 4-channel timer configuration/mask/delay/clear operations.
// Replayable from result.json command (+SW_SEED=<seed>) and manifest.
// ============================================================================
class soc_stress_test extends soc_base_test;
  `uvm_component_utils(soc_stress_test)

  function new(string name = "soc_stress_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_cfg();
    cfg.expect_axi_activity = 1'b1;
    cfg.expect_sram_access  = 1'b1;
    cfg.expect_apb_activity = 1'b1;
    cfg.expect_timer_ops    = 1'b1;
    cfg.expect_fw_pass      = 1'b1;
    cfg.max_fw_cycles       = 400000;
  endfunction
endclass
