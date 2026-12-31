// ============================================================================
// Reset driver: drives clk_rst_if.rst_n (active low)
//   Uses the interface negedge clocking block to avoid posedge sampling races.
// ============================================================================
class reset_driver extends uvm_driver #(reset_item);
  `uvm_component_utils(reset_driver)

  reset_agent_cfg cfg;
  virtual clk_rst_if vif;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(reset_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("RST_DRV", "reset_agent_cfg 'cfg' not found in config_db")
    if (cfg == null || cfg.vif == null)
      `uvm_fatal("RST_DRV", "reset_agent_cfg.vif is null")
    vif = cfg.vif;
  endfunction

  task run_phase(uvm_phase phase);
    reset_item req;
    vif.rst_n = 1'b0;
    forever begin
      seq_item_port.get_next_item(req);
      `uvm_info("RST_DRV", {"Asserting reset: ", req.convert2string()}, UVM_MEDIUM)
      @(vif.drv_cb);
      vif.drv_cb.rst_n <= 1'b0;
      repeat (req.hold_cycles) @(vif.drv_cb);
      vif.drv_cb.rst_n <= 1'b1;
      repeat (req.post_cycles) @(vif.drv_cb);
      if (cfg.state != null) req.epoch = cfg.state.epoch;
      req.complete = 1'b1;
      `uvm_info("RST_DRV", "Reset released", UVM_MEDIUM)
      seq_item_port.item_done();
    end
  endtask
endclass
