// ============================================================================
// Error-response test (EV-06/EV-07): firmware scenario 4 issues a load from
// the ERR address region (0x2000_0000), expects SLVERR and handles it via the
// C910 load-access-fault trap. The scoreboard allows the ERR region and
// verifies that every ERR-region AXI response is SLVERR.
// ============================================================================
class soc_error_response_test extends soc_base_test;
  `uvm_component_utils(soc_error_response_test)

  function new(string name = "soc_error_response_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_cfg();
    cfg.expect_axi_activity = 1'b1;
    cfg.expect_sram_access  = 1'b0;
    cfg.expect_apb_activity = 1'b0;
    cfg.expect_timer_ops    = 1'b0;
    cfg.expect_timer_irq    = 1'b0;
    cfg.expect_plic_irq     = 1'b0;
    cfg.expect_fw_pass      = 1'b1;
    cfg.allow_err_region    = 1'b1;
    cfg.expect_err_slverr   = 1'b1;
  endfunction
endclass
