// ============================================================================
// Virtual sequencer: central handles for virtual sequences
// ============================================================================
class soc_virtual_sequencer extends uvm_sequencer;
  `uvm_component_utils(soc_virtual_sequencer)

  soc_env_cfg cfg;
  uvm_sequencer #(reset_item) reset_sqr;
  // Extension points for future active agents:
  //   uvm_sequencer #(axi_item) axi_sqr;
  //   uvm_sequencer #(apb_item) apb_sqr;
  //   uvm_sequencer #(irq_item) irq_sqr;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction
endclass
