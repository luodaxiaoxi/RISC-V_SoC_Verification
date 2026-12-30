// ============================================================================
// Memory test: firmware performs SRAM read/write checks; UVM verifies SRAM
// accesses observed on the AXI bus and firmware PASS.
// ============================================================================
class soc_memory_test extends soc_base_test;
  `uvm_component_utils(soc_memory_test)

  function new(string name = "soc_memory_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_cfg();
    cfg.expect_axi_activity = 1'b1;
    cfg.expect_sram_access  = 1'b1;
    cfg.check_addr_ranges   = 1'b1;
  endfunction

  virtual function soc_base_vseq create_vseq();
    return sram_check_vseq::type_id::create("vseq");
  endfunction
endclass
