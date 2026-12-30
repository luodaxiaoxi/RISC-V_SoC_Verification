// ============================================================================
// Stress test placeholder: runs smoke firmware with extended timeout.
// Extend with random seeds / reset injection / interrupt stress when more
// SoC features (DMA, multiple timers, low power) are integrated.
// ============================================================================
class soc_stress_test extends soc_base_test;
  `uvm_component_utils(soc_stress_test)

  function new(string name = "soc_stress_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_cfg();
    cfg.expect_axi_activity = 1'b1;
    cfg.expect_apb_activity = 1'b1;
    cfg.expect_timer_ops    = 1'b1;
    cfg.max_fw_cycles       = 400000;
  endfunction
endclass
