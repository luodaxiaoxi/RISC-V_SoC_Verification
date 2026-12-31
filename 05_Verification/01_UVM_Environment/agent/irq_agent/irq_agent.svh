// ============================================================================
// Interrupt agent (passive monitor)
// ============================================================================
class irq_agent extends uvm_agent;
  `uvm_component_utils(irq_agent)

  irq_agent_cfg cfg;
  irq_monitor   mon;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(irq_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("IRQ_AGT", "irq_agent_cfg 'cfg' not found in config_db")
    if (cfg == null)
      `uvm_fatal("IRQ_AGT", "irq_agent_cfg is null")
    if (cfg.vif == null)
      `uvm_fatal("IRQ_AGT", "irq_agent_cfg.vif is null")
    if (cfg.active != UVM_PASSIVE)
      `uvm_fatal("IRQ_AGT", "ACTIVE mode is not supported for irq_agent in SoC TB (use passive monitor or standalone IP bench)")
    uvm_config_db#(irq_agent_cfg)::set(this, "mon", "cfg", cfg);
    mon = irq_monitor::type_id::create("mon", this);
  endfunction
endclass
