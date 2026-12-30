// ============================================================================
// Reset test: extended reset assertion, quiet-output check during reset,
// normal boot after reset release
// ============================================================================
class soc_reset_test extends soc_base_test;
  `uvm_component_utils(soc_reset_test)

  function new(string name = "soc_reset_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_cfg();
    cfg.expect_axi_activity = 1'b1;
    cfg.expect_apb_activity = 1'b1;
  endfunction

  virtual function soc_base_vseq create_vseq();
    return soc_reset_vseq::type_id::create("vseq");
  endfunction
endclass
