// ============================================================================
// AXI agent (passive monitor; CPU BIU is the only master in the minimal SoC)
// ============================================================================
class axi_agent extends uvm_agent;
  `uvm_component_utils(axi_agent)

  axi_monitor mon;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    mon = axi_monitor::type_id::create("mon", this);
  endfunction
endclass
