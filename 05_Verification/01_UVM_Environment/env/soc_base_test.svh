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
    super.build_phase(phase);
    cfg = soc_env_cfg::type_id::create("cfg");

    if (!uvm_config_db#(virtual clk_rst_if)::get(this, "", "clk_rst_vif", cfg.clk_rst_vif))
      `uvm_fatal("TEST", "clk_rst_vif not found in config_db")
    if (!uvm_config_db#(virtual axi_if)::get(this, "", "axi_vif", cfg.axi_vif))
      `uvm_fatal("TEST", "axi_vif not found in config_db")
    if (!uvm_config_db#(virtual apb_if)::get(this, "", "apb_vif", cfg.apb_vif))
      `uvm_fatal("TEST", "apb_vif not found in config_db")
    if (!uvm_config_db#(virtual irq_if)::get(this, "", "irq_vif", cfg.irq_vif))
      `uvm_fatal("TEST", "irq_vif not found in config_db")
    if (!uvm_config_db#(virtual status_if)::get(this, "", "status_vif", cfg.status_vif))
      `uvm_fatal("TEST", "status_vif not found in config_db")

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
  endfunction

  task run_phase(uvm_phase phase);
    soc_base_vseq vseq;
    phase.raise_objection(this);
    vseq = create_vseq();
    if (vseq == null)
      `uvm_fatal("TEST", "create_vseq() returned null")
    `uvm_info("TEST", $sformatf("Starting virtual sequence %s", vseq.get_type_name()), UVM_LOW)
    vseq.start(env.vsqr);
    repeat (5) @(posedge cfg.clk_rst_vif.clk);
    phase.drop_objection(this);
  endtask
endclass
