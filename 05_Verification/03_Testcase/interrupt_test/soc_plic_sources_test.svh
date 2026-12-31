// ============================================================================
// PLIC all-timer-sources test (EV-09)
//   Firmware scenario 6 exercises timer_irq[0..3] -> PLIC sources 18..21:
//   threshold masking (all pending, none delivered), priority arbitration
//   (claim/complete all four in priority order), enable-bit masking with
//   pending retention, and later delivery after unmasking.
// ============================================================================
class soc_plic_sources_test extends soc_base_test;
  `uvm_component_utils(soc_plic_sources_test)

  function new(string name = "soc_plic_sources_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_cfg();
    cfg.expect_axi_activity = 1'b1;
    cfg.expect_apb_activity = 1'b1;
    cfg.expect_timer_ops    = 1'b1;
    cfg.expect_timer_irq    = 1'b1;
    cfg.expect_plic_irq     = 1'b1;
    cfg.expect_plic_all_sources = 1'b1;
  endfunction
endclass
