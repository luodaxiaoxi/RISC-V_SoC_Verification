// ============================================================================
// Environment configuration object
// ============================================================================
class soc_env_cfg extends uvm_object;
  `uvm_object_utils(soc_env_cfg)

  // virtual interfaces (bound in tb_top via config_db)
  virtual clk_rst_if clk_rst_vif;
  virtual axi_if     axi_vif;
  virtual apb_if     apb_vif;
  virtual irq_if     irq_vif;
  virtual status_if  status_vif;

  // agent modes
  uvm_active_passive_enum axi_active = UVM_PASSIVE;
  uvm_active_passive_enum apb_active = UVM_PASSIVE;
  uvm_active_passive_enum irq_active = UVM_PASSIVE;

  // feature availability (minimal SoC)
  bit has_dma   = 1'b0;
  bit has_power = 1'b0;

  // scoreboard expectation flags (overridden by tests)
  bit expect_axi_activity   = 1'b1;
  bit expect_sram_access    = 1'b0;
  bit expect_apb_activity   = 1'b0;
  bit expect_timer_ops      = 1'b0;
  bit expect_timer_irq      = 1'b0;
  bit expect_plic_irq       = 1'b0;
  bit check_addr_ranges     = 1'b1;
  bit check_timer_readback  = 1'b1;

  // timeout (cycles) waiting for firmware completion
  int unsigned max_fw_cycles = 200000;

  soc_shared_state state;

  function new(string name = "soc_env_cfg");
    super.new(name);
    state = soc_shared_state::type_id::create("state");
  endfunction
endclass
