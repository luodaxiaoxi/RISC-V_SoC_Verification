// ============================================================================
// APB agent
//   NOTE: In the minimal SoC the APB bridge is driven by the C910 firmware
//   (CPU master). Therefore the APB agent is used in PASSIVE monitor mode.
//   An active APB sequencer/driver is intentionally left as an extension
//   point (see 02_Sequence/bus_sequence/README.md).
// ============================================================================
class apb_agent extends uvm_agent;
  `uvm_component_utils(apb_agent)

  apb_monitor mon;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    mon = apb_monitor::type_id::create("mon", this);
  endfunction
endclass
