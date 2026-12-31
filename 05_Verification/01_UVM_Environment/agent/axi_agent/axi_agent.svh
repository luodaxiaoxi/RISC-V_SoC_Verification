// ============================================================================
// AXI agent (passive monitor in SoC TB; active driver+sequencer only in IP bench)
// ============================================================================
class axi_agent extends uvm_agent;
  `uvm_component_utils(axi_agent)

  axi_agent_cfg cfg;
  axi_monitor   mon;
  axi_driver    drv;
  uvm_sequencer #(axi_item) sqr;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(axi_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("AXI_AGT", "axi_agent_cfg 'cfg' not found in config_db")
    if (cfg == null)
      `uvm_fatal("AXI_AGT", "axi_agent_cfg is null")
    if (cfg.vif == null)
      `uvm_fatal("AXI_AGT", "axi_agent_cfg.vif is null")
    if (cfg.active == UVM_ACTIVE) begin
      if (!cfg.allow_active)
        `uvm_fatal("AXI_AGT", "ACTIVE mode is not supported for axi_agent in SoC TB (set allow_active only in standalone IP bench)")
      uvm_config_db#(axi_agent_cfg)::set(this, "drv", "cfg", cfg);
      drv = axi_driver::type_id::create("drv", this);
      sqr = new("sqr", this);
    end else if (cfg.active != UVM_PASSIVE) begin
      `uvm_fatal("AXI_AGT", "Unsupported axi_agent mode")
    end
    uvm_config_db#(axi_agent_cfg)::set(this, "mon", "cfg", cfg);
    mon = axi_monitor::type_id::create("mon", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (drv != null && sqr != null)
      drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction
endclass
