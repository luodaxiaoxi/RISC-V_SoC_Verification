// ============================================================================
// Environment configuration object (EV-03)
//   - System-level VIFs (clk/rst, status) live here.
//   - Bus/reset agent VIFs + modes live in typed per-agent cfg objects.
// ============================================================================
class soc_env_cfg extends uvm_object;
  `uvm_object_utils(soc_env_cfg)

  // Completion protocol configuration
  int unsigned expected_test_id = 1;
  bit expect_fw_completion = 1'b1;

  // Typed per-agent configurations (single source for each agent's VIF/mode)
  axi_agent_cfg   axi_cfg;
  apb_agent_cfg   apb_cfg;
  irq_agent_cfg   irq_cfg;
  reset_agent_cfg rst_cfg;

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
  bit expect_plic_all_sources = 1'b0;
  bit expect_fw_pass        = 1'b1;
  bit allow_err_region      = 1'b0;
  bit expect_err_slverr     = 1'b0;
  bit check_addr_ranges     = 1'b1;
  bit check_timer_readback  = 1'b1;
  bit check_bridge          = 1'b1;

  // Memory model initialization paths (from tb plusargs when available)
  string mem_inst_pat = "../../sw/build/inst.pat";
  string mem_data_pat = "../../sw/build/data.pat";

  // timeout (cycles) waiting for firmware completion
  int unsigned max_fw_cycles = 200000;
  // bounded quiesce/drain before test drops objection
  int unsigned drain_quiet_cycles = 8;
  int unsigned max_drain_cycles   = 5000;

  soc_shared_state state;

  function new(string name = "soc_env_cfg");
    super.new(name);
    state   = soc_shared_state::type_id::create("state");
    axi_cfg = axi_agent_cfg::type_id::create("axi_cfg");
    apb_cfg = apb_agent_cfg::type_id::create("apb_cfg");
    irq_cfg = irq_agent_cfg::type_id::create("irq_cfg");
    rst_cfg = reset_agent_cfg::type_id::create("rst_cfg");
  endfunction
endclass
