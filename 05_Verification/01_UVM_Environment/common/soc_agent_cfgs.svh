// ============================================================================
// Typed per-agent configuration objects (EV-03)
//   Each agent owns its virtual interface and mode via its own cfg object.
//   The environment no longer duplicates bus VIFs in soc_env_cfg.
// ============================================================================
class axi_agent_cfg extends uvm_object;
  `uvm_object_utils(axi_agent_cfg)

  virtual axi_if vif;
  uvm_active_passive_enum active = UVM_PASSIVE;
  bit allow_active = 1'b0; // only standalone IP benches may enable active mode
  soc_shared_state state;

  function new(string name = "axi_agent_cfg");
    super.new(name);
  endfunction

  virtual function string convert2string();
    return $sformatf("axi_agent_cfg active=%s vif=%s",
                     active.name(), (vif == null) ? "NULL" : "set");
  endfunction
endclass

class apb_agent_cfg extends uvm_object;
  `uvm_object_utils(apb_agent_cfg)

  virtual apb_if vif;
  uvm_active_passive_enum active = UVM_PASSIVE;
  bit allow_active = 1'b0; // only standalone IP benches may enable active mode
  bit timer_slot_only = 1'b1;
  soc_shared_state state;

  function new(string name = "apb_agent_cfg");
    super.new(name);
  endfunction

  virtual function string convert2string();
    return $sformatf("apb_agent_cfg active=%s vif=%s",
                     active.name(), (vif == null) ? "NULL" : "set");
  endfunction
endclass

class irq_agent_cfg extends uvm_object;
  `uvm_object_utils(irq_agent_cfg)

  virtual irq_if vif;
  uvm_active_passive_enum active = UVM_PASSIVE;
  soc_shared_state state;

  function new(string name = "irq_agent_cfg");
    super.new(name);
  endfunction

  virtual function string convert2string();
    return $sformatf("irq_agent_cfg active=%s vif=%s",
                     active.name(), (vif == null) ? "NULL" : "set");
  endfunction
endclass

class reset_agent_cfg extends uvm_object;
  `uvm_object_utils(reset_agent_cfg)

  virtual clk_rst_if vif;
  uvm_active_passive_enum active = UVM_ACTIVE;
  soc_shared_state state;

  function new(string name = "reset_agent_cfg");
    super.new(name);
  endfunction

  virtual function string convert2string();
    return $sformatf("reset_agent_cfg active=%s vif=%s",
                     active.name(), (vif == null) ? "NULL" : "set");
  endfunction
endclass
