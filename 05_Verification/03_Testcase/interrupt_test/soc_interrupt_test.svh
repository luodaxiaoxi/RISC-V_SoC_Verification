// ============================================================================
// Interrupt test: timer interrupt -> irq_concentrator -> PLIC -> CPU
// ============================================================================
class soc_interrupt_test extends soc_base_test;
  `uvm_component_utils(soc_interrupt_test)

  function new(string name = "soc_interrupt_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_cfg();
    cfg.expect_axi_activity = 1'b1;
    cfg.expect_apb_activity = 1'b1;
    cfg.expect_timer_ops    = 1'b1;
    cfg.expect_timer_irq    = 1'b1;
    cfg.expect_plic_irq     = 1'b1;
  endfunction

  virtual function soc_base_vseq create_vseq();
    return soc_interrupt_vseq::type_id::create("vseq");
  endfunction
endclass
