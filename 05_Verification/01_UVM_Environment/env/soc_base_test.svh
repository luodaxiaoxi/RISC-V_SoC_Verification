// ============================================================================
// Base test: builds env, runs the virtual sequence selected by create_vseq()
// ============================================================================
class soc_base_test extends uvm_test;
  `uvm_component_utils(soc_base_test)

  soc_env     env;
  soc_env_cfg cfg;

  function new(string name = "soc_base_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  // Derived tests override this to change scoreboard expectations
  virtual function void configure_cfg();
  endfunction

  // Derived tests override this to choose the virtual sequence
  virtual function soc_base_vseq create_vseq();
    return soc_smoke_vseq::type_id::create("vseq");
  endfunction

  function void build_phase(uvm_phase phase);
    int tid_arg;
    string pat_path;
    super.build_phase(phase);
    cfg = soc_env_cfg::type_id::create("cfg");

    // Bind each interface into its single owner config (no wildcard, no
    // duplicate bus VIF copies in soc_env_cfg).
    if (!uvm_config_db#(virtual clk_rst_if)::get(this, "", "clk_rst_vif", cfg.rst_cfg.vif))
      `uvm_fatal("TEST", "clk_rst_vif not found in config_db")
    if (!uvm_config_db#(virtual axi_if)::get(this, "", "axi_vif", cfg.axi_cfg.vif))
      `uvm_fatal("TEST", "axi_vif not found in config_db")
    if (!uvm_config_db#(virtual apb_if)::get(this, "", "apb_vif", cfg.apb_cfg.vif))
      `uvm_fatal("TEST", "apb_vif not found in config_db")
    if (!uvm_config_db#(virtual irq_if)::get(this, "", "irq_vif", cfg.irq_cfg.vif))
      `uvm_fatal("TEST", "irq_vif not found in config_db")

    if ($value$plusargs("SW_TEST_ID=%d", tid_arg))
      cfg.expected_test_id = tid_arg;
    if ($value$plusargs("INST_PAT=%s", pat_path))
      cfg.mem_inst_pat = pat_path;
    if ($value$plusargs("DATA_PAT=%s", pat_path))
      cfg.mem_data_pat = pat_path;

    cfg.state.reset();
    configure_cfg();

    uvm_config_db#(soc_env_cfg)::set(this, "env", "cfg", cfg);
    env = soc_env::type_id::create("env", this);
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    if (env != null && env.regmodel != null)
      `uvm_info("RAL", $sformatf("Timer RAL mirror: t1_load=0x%08h t1_ctrl=0x%08h t1_status=0x%08h",
                env.regmodel.t1_load.get_mirrored_value(),
                env.regmodel.t1_ctrl.get_mirrored_value(),
                env.regmodel.t1_status.get_mirrored_value()), UVM_LOW)
    if (cfg != null && cfg.state != null)
      `uvm_info("TEST_COMPLETE", $sformatf(
        "test=%s time=%0t epoch=%0d pending_axi=%0d pending_apb=%0d",
        get_type_name(), $time, cfg.state.epoch,
        cfg.state.pending_axi_txns, cfg.state.pending_apb_txns), UVM_LOW)
  endfunction

  // Bounded drain: wait until AXI/APB pending transactions stay zero for a
  // quiet window, then allow the test to drop its objection. Background CPU
  // fetch is allowed; a stuck pending transaction fails after max_drain_cycles.
  virtual task drain_before_drop();
    int unsigned quiet = 0;
    int unsigned cycles = 0;
    while (quiet < cfg.drain_quiet_cycles && cycles < cfg.max_drain_cycles) begin
      @(posedge cfg.rst_cfg.vif.clk);
      cycles++;
      if (cfg.state.pending_axi_txns == 0 && cfg.state.pending_apb_txns == 0)
        quiet++;
      else
        quiet = 0;
    end
    if (quiet < cfg.drain_quiet_cycles)
      `uvm_error("TEST", $sformatf(
        "Bounded drain timeout after %0d cycles (pending AXI=%0d APB=%0d)",
        cycles, cfg.state.pending_axi_txns, cfg.state.pending_apb_txns))
    else
      `uvm_info("TEST", $sformatf(
        "Bounded drain complete in %0d cycles (quiet=%0d)", cycles, quiet),
        UVM_MEDIUM)
  endtask

  task run_phase(uvm_phase phase);
    soc_base_vseq vseq;
    phase.raise_objection(this);
    vseq = create_vseq();
    if (vseq == null)
      `uvm_fatal("TEST", "create_vseq() returned null")
    `uvm_info("TEST", $sformatf("Starting virtual sequence %s", vseq.get_type_name()), UVM_LOW)
    vseq.start(env.vsqr);
    drain_before_drop();
    phase.drop_objection(this);
  endtask
endclass
