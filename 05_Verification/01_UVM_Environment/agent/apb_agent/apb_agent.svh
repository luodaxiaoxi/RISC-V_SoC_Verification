// ============================================================================
// APB agent (passive in SoC TB; active driver+sequencer only in IP bench)
// ============================================================================
class apb_agent extends uvm_agent;
  `uvm_component_utils(apb_agent)

  apb_agent_cfg cfg;
  apb_monitor   mon;
  apb_driver    drv;
  uvm_sequencer #(apb_item) sqr;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(apb_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("APB_AGT", "apb_agent_cfg 'cfg' not found in config_db")
    if (cfg == null)
      `uvm_fatal("APB_AGT", "apb_agent_cfg is null")
    if (cfg.vif == null)
      `uvm_fatal("APB_AGT", "apb_agent_cfg.vif is null")
    if (cfg.active == UVM_ACTIVE) begin
      if (!cfg.allow_active)
        `uvm_fatal("APB_AGT", "ACTIVE mode is not supported for apb_agent in SoC TB (set allow_active only in standalone IP bench)")
      uvm_config_db#(apb_agent_cfg)::set(this, "drv", "cfg", cfg);
      drv = apb_driver::type_id::create("drv", this);
      sqr = new("sqr", this);
    end else if (cfg.active != UVM_PASSIVE) begin
      `uvm_fatal("APB_AGT", "Unsupported apb_agent mode")
    end
    uvm_config_db#(apb_agent_cfg)::set(this, "mon", "cfg", cfg);
    mon = apb_monitor::type_id::create("mon", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (drv != null && sqr != null)
      drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction
endclass
