// ============================================================================
// DMA test placeholder: the minimal SoC has no DMA engine (04_RTL/dma reserved).
// Runs the smoke firmware flow and prints a roadmap note.
// ============================================================================
class soc_dma_test extends soc_base_test;
  `uvm_component_utils(soc_dma_test)

  function new(string name = "soc_dma_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_cfg();
    cfg.has_dma = 1'b0;
    cfg.expect_axi_activity = 1'b1;
  endfunction

  task run_phase(uvm_phase phase);
    `uvm_info("DMA_TEST", "Minimal SoC has no DMA block; running smoke flow as placeholder", UVM_LOW)
    super.run_phase(phase);
  endtask
endclass
