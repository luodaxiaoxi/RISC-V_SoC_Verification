// ============================================================================
// Interrupt agent (passive monitor)
// ============================================================================
class irq_agent extends uvm_agent;
  `uvm_component_utils(irq_agent)

  irq_monitor mon;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    mon = irq_monitor::type_id::create("mon", this);
  endfunction
endclass
