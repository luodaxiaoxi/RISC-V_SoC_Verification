// ============================================================================
// Smoke test: reset + boot firmware + observe AXI/APB traffic + firmware PASS
// ============================================================================
class soc_smoke_test extends soc_base_test;
  `uvm_component_utils(soc_smoke_test)

  function new(string name = "soc_smoke_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_cfg();
    cfg.expect_axi_activity = 1'b1;
    cfg.check_addr_ranges   = 1'b1;
  endfunction
endclass
