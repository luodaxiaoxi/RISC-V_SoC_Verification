// ============================================================================
// Reset agent (active driver + passive reset event monitor)
// ============================================================================
class reset_agent extends uvm_agent;
  `uvm_component_utils(reset_agent)

  reset_agent_cfg              cfg;
  reset_driver                 drv;
  reset_monitor                mon;
  uvm_sequencer #(reset_item)  sqr;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(reset_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("RST_AGT", "reset_agent_cfg 'cfg' not found in config_db")
    if (cfg == null)
      `uvm_fatal("RST_AGT", "reset_agent_cfg is null")
    if (cfg.vif == null)
      `uvm_fatal("RST_AGT", "reset_agent_cfg.vif is null")
    if (cfg.active != UVM_ACTIVE)
      `uvm_fatal("RST_AGT", "reset_agent requires ACTIVE mode (passive reset monitor is not implemented)")
    uvm_config_db#(reset_agent_cfg)::set(this, "drv", "cfg", cfg);
    uvm_config_db#(reset_agent_cfg)::set(this, "mon", "cfg", cfg);
    drv = reset_driver::type_id::create("drv", this);
    mon = reset_monitor::type_id::create("mon", this);
    sqr = new("sqr", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (drv != null && sqr != null)
      drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction
endclass
