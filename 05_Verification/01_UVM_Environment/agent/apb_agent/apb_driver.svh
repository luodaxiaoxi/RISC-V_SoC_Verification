// ============================================================================
// Active APB master driver - ONLY for standalone IP benches (EV-10).
// Fixed two-cycle SETUP -> ACCESS (no PREADY/PSLVERR on this DUT interface).
// ============================================================================
class apb_driver extends uvm_driver #(apb_item);
  `uvm_component_utils(apb_driver)

  apb_agent_cfg cfg;
  virtual apb_if vif;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(apb_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("APB_DRV", "apb_agent_cfg 'cfg' not found in config_db")
    if (cfg == null || cfg.vif == null)
      `uvm_fatal("APB_DRV", "apb_agent_cfg.vif is null")
    if (cfg.active != UVM_ACTIVE || !cfg.allow_active)
      `uvm_fatal("APB_DRV", "apb_driver is only allowed in standalone active IP benches")
    vif = cfg.vif;
  endfunction

  task run_phase(uvm_phase phase);
    apb_item req;
    vif.psel    = 1'b0;
    vif.penable = 1'b0;
    vif.pwrite  = 1'b0;
    vif.paddr   = '0;
    vif.pwdata  = '0;
    forever begin
      seq_item_port.get_next_item(req);
      req.complete = 1'b0;
      req.canceled = 1'b0;
      @(negedge vif.clk);
      vif.psel    = 1'b1;
      vif.penable = 1'b0;
      vif.pwrite  = req.write;
      vif.paddr   = req.addr;
      vif.pwdata  = req.data;
      @(vif.mon_cb);
      @(negedge vif.clk);
      vif.penable = 1'b1;
      @(vif.mon_cb);
      if (!req.write)
        req.data = vif.mon_cb.prdata;
      req.resp     = 2'b00;
      req.end_time = $time;
      req.complete = 1'b1;
      @(negedge vif.clk);
      vif.psel    = 1'b0;
      vif.penable = 1'b0;
      seq_item_port.item_done();
    end
  endtask
endclass
