// ============================================================================
// Reset agent (active: sequencer + driver)
// ============================================================================
class reset_agent extends uvm_agent;
  `uvm_component_utils(reset_agent)

  reset_driver                 drv;
  uvm_sequencer #(reset_item)  sqr;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (get_is_active() == UVM_ACTIVE) begin
      drv = reset_driver::type_id::create("drv", this);
      sqr = new("sqr", this);
    end
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (get_is_active() == UVM_ACTIVE)
      drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction
endclass
