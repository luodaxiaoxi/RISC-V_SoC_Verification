// ============================================================================
// SoC UVM environment
// ============================================================================
class soc_env extends uvm_env;
  `uvm_component_utils(soc_env)

  soc_env_cfg cfg;

  axi_agent   axi_agt;
  apb_agent   apb_agt;
  irq_agent   irq_agt;
  reset_agent rst_agt;

  soc_scoreboard           sb;
  soc_coverage_collector   cov;
  soc_ref_model            ref_model;
  soc_memory_model         mem_model;
  soc_status_monitor       status_mon;
  soc_bridge_checker       brg_chk;

  timer_reg_block          regmodel;
  apb_reg_adapter          reg_adapter;
  uvm_reg_predictor #(apb_item) reg_predictor;

  soc_virtual_sequencer    vsqr;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(soc_env_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("SOC_ENV", "soc_env_cfg not found in config_db")
    if (cfg == null)
      `uvm_fatal("SOC_ENV", "soc_env_cfg is null")
    if (cfg.axi_cfg == null || cfg.apb_cfg == null ||
        cfg.irq_cfg == null || cfg.rst_cfg == null)
      `uvm_fatal("SOC_ENV", "typed per-agent cfg is null in soc_env_cfg")
    cfg.axi_cfg.state = cfg.state;
    cfg.apb_cfg.state = cfg.state;
    cfg.irq_cfg.state = cfg.state;
    cfg.rst_cfg.state = cfg.state;

    // Pass typed per-agent cfg along explicit child component paths.
    uvm_config_db#(axi_agent_cfg)::set(this, "axi_agt", "cfg", cfg.axi_cfg);
    uvm_config_db#(apb_agent_cfg)::set(this, "apb_agt", "cfg", cfg.apb_cfg);
    uvm_config_db#(irq_agent_cfg)::set(this, "irq_agt", "cfg", cfg.irq_cfg);
    uvm_config_db#(reset_agent_cfg)::set(this, "rst_agt", "cfg", cfg.rst_cfg);

    axi_agt = axi_agent::type_id::create("axi_agt", this);
    apb_agt = apb_agent::type_id::create("apb_agt", this);
    irq_agt = irq_agent::type_id::create("irq_agt", this);
    rst_agt = reset_agent::type_id::create("rst_agt", this);

    sb  = soc_scoreboard::type_id::create("sb", this);
    cov = soc_coverage_collector::type_id::create("cov", this);
    status_mon = soc_status_monitor::type_id::create("status_mon", this);
    brg_chk = soc_bridge_checker::type_id::create("brg_chk", this);

    ref_model = soc_ref_model::type_id::create("ref_model");
    mem_model = soc_memory_model::type_id::create("mem_model");
    mem_model.load_pat(cfg.mem_inst_pat, SOC_ROM_BASE);
    mem_model.load_pat(cfg.mem_data_pat, SOC_SRAM_BASE);

    regmodel    = timer_reg_block::type_id::create("regmodel");
    regmodel.build();
    reg_adapter = apb_reg_adapter::type_id::create("reg_adapter");
    reg_predictor = new("reg_predictor", this);

    vsqr = soc_virtual_sequencer::type_id::create("vsqr", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);

    // AXI monitor -> scoreboard + coverage
    axi_agt.mon.ap.connect(sb.axi_imp);
    axi_agt.mon.ap.connect(cov.axi_imp);

    // APB monitor -> scoreboard + predictor (RAL) + coverage
    apb_agt.mon.ap.connect(sb.apb_imp);
    apb_agt.mon.ap.connect(reg_predictor.bus_in);
    apb_agt.mon.ap.connect(cov.apb_imp);

    // IRQ monitor -> scoreboard + coverage
    irq_agt.mon.ap.connect(sb.irq_imp);
    irq_agt.mon.ap.connect(cov.irq_imp);

    // Reset event monitor -> scoreboard + coverage reset lifecycle tracking
    rst_agt.mon.ap.connect(sb.reset_imp);
    rst_agt.mon.ap.connect(cov.reset_imp);

    // Completion mailbox monitor subscribes to AXI writes
    axi_agt.mon.ap.connect(status_mon.axi_imp);

    // Bridge correlation: AXI timer-window transactions <-> APB timer slot
    axi_agt.mon.ap.connect(brg_chk.axi_imp);
    apb_agt.mon.ap.connect(brg_chk.apb_imp);
    rst_agt.mon.ap.connect(brg_chk.reset_imp);

    // RAL predictor setup (passive prediction from observed APB traffic)
    reg_predictor.map     = regmodel.default_map;
    reg_predictor.adapter = reg_adapter;

    // shared handles
    sb.cfg       = cfg;
    sb.state     = cfg.state;
    sb.ref_model = ref_model;
    sb.mem_model = mem_model;
    sb.regmodel  = regmodel;
    status_mon.cfg   = cfg;
    status_mon.state = cfg.state;
    brg_chk.enable   = cfg.check_bridge;
    cov.state    = cfg.state;

    vsqr.cfg       = cfg;
    vsqr.reset_sqr = rst_agt.sqr;
  endfunction
endclass
