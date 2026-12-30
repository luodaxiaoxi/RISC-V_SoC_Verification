// ============================================================================
// Bus test: AXI + APB protocol activity and timer register access checks
// ============================================================================
class soc_bus_test extends soc_base_test;
  `uvm_component_utils(soc_bus_test)

  function new(string name = "soc_bus_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_cfg();
    cfg.expect_axi_activity = 1'b1;
    cfg.expect_apb_activity = 1'b1;
    cfg.expect_timer_ops    = 1'b1;
    cfg.check_addr_ranges   = 1'b1;
    cfg.check_timer_readback = 1'b1;
  endfunction
endclass
