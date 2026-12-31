// ============================================================================
// Standalone SRAM AXI IP bench test (EV-10)
//   - drives ONLY the independent IP-bench AXI interface + axi_slave128 instance
//   - main SoC CPU stays in reset; no second driver on DUT-driven nets
//   - reuses axi_agent/monitor, soc_scoreboard and soc_ref_model classes
// ============================================================================
class soc_sram_axi_bench_test extends soc_base_test;
  `uvm_component_utils(soc_sram_axi_bench_test)

  axi_agent     ip_axi_agt;
  axi_agent_cfg ip_axi_cfg;
  virtual axi_if ip_vif;
  virtual ip_ctrl_if ip_ctrl_vif;
  uvm_tlm_analysis_fifo #(axi_item) axi_fifo;

  soc_env_cfg    ip_sb_cfg;
  soc_scoreboard ip_sb;
  soc_ref_model  ip_ref_model;
  soc_memory_model ip_mem_model;
  uvm_tlm_analysis_fifo #(axi_item) sb_fifo_unused;

  function new(string name = "soc_sram_axi_bench_test",
               uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_cfg();
    cfg.expect_axi_activity = 1'b0;
    cfg.expect_sram_access  = 1'b0;
    cfg.expect_apb_activity = 1'b0;
    cfg.expect_timer_ops    = 1'b0;
    cfg.expect_timer_irq    = 1'b0;
    cfg.expect_plic_irq     = 1'b0;
    cfg.expect_fw_pass      = 1'b0;
    cfg.expect_fw_completion = 1'b0;
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual axi_if)::get(this, "", "ip_axi_vif", ip_vif))
      `uvm_fatal("SRAM_BENCH", "ip_axi_vif not found in config_db")
    if (!uvm_config_db#(virtual ip_ctrl_if)::get(this, "", "ip_ctrl_vif", ip_ctrl_vif))
      `uvm_fatal("SRAM_BENCH", "ip_ctrl_vif not found in config_db")

    ip_sb_cfg = soc_env_cfg::type_id::create("ip_sb_cfg");
    ip_sb_cfg.expect_axi_activity = 1'b0;
    ip_sb_cfg.expect_sram_access  = 1'b0;
    ip_sb_cfg.expect_apb_activity = 1'b0;
    ip_sb_cfg.expect_timer_ops    = 1'b0;
    ip_sb_cfg.expect_timer_irq    = 1'b0;
    ip_sb_cfg.expect_plic_irq     = 1'b0;
    ip_sb_cfg.expect_fw_pass      = 1'b0;
    cfg.expect_fw_completion = 1'b0;
    ip_sb_cfg.check_addr_ranges   = 1'b1;

    ip_axi_cfg = axi_agent_cfg::type_id::create("ip_axi_cfg");
    ip_axi_cfg.vif = ip_vif;
    ip_axi_cfg.active = UVM_ACTIVE;
    ip_axi_cfg.allow_active = 1'b1;
    ip_axi_cfg.state = ip_sb_cfg.state;
    uvm_config_db#(axi_agent_cfg)::set(this, "ip_axi_agt", "cfg", ip_axi_cfg);
    ip_axi_agt = axi_agent::type_id::create("ip_axi_agt", this);
    axi_fifo = new("axi_fifo", this);

    ip_ref_model = soc_ref_model::type_id::create("ip_ref_model");
    ip_mem_model = soc_memory_model::type_id::create("ip_mem_model");
    ip_sb = soc_scoreboard::type_id::create("ip_sb", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    ip_axi_agt.mon.ap.connect(axi_fifo.analysis_export);
    ip_axi_agt.mon.ap.connect(ip_sb.axi_imp);
    ip_sb.cfg = ip_sb_cfg;
    ip_sb.state = ip_sb_cfg.state;
    ip_sb.ref_model = ip_ref_model;
    ip_sb.mem_model = ip_mem_model;
  endfunction

  task run_phase(uvm_phase phase);
    sram_rw_axi_seq rw_seq;
    sram_burst_axi_seq burst_seq;
    axi_item tr;
    int unsigned n_items = 0;
    int unsigned n_reads = 0;
    int unsigned n_writes = 0;

    phase.raise_objection(this);
    @(negedge ip_ctrl_vif.clk);
    ip_ctrl_vif.rst_n = 1'b1;
    repeat (4) @(posedge ip_ctrl_vif.clk);

    rw_seq = sram_rw_axi_seq::type_id::create("rw_seq");
    rw_seq.num_beats = 4;
    rw_seq.start(ip_axi_agt.sqr);
    if (rw_seq.errors != 0)
      `uvm_error("SRAM_BENCH", $sformatf("single-beat sequence errors=%0d", rw_seq.errors))

    burst_seq = sram_burst_axi_seq::type_id::create("burst_seq");
    burst_seq.start(ip_axi_agt.sqr);
    if (burst_seq.errors != 0)
      `uvm_error("SRAM_BENCH", $sformatf("burst sequence errors=%0d", burst_seq.errors))

    repeat (8) @(posedge ip_ctrl_vif.clk);
    while (axi_fifo.try_get(tr)) begin
      n_items++;
      if (tr.dir == AXI_READ) n_reads++; else n_writes++;
      if (!tr.complete || tr.canceled)
        `uvm_error("SRAM_BENCH", "monitor item not complete")
      if (tr.data.size() != (tr.len + 1))
        `uvm_error("SRAM_BENCH", $sformatf(
          "monitor item beat count %0d != len+1 %0d",
          tr.data.size(), tr.len + 1))
      if (tr.last_q.size() != tr.data.size())
        `uvm_error("SRAM_BENCH", "monitor item missing per-beat LAST info")
      if (tr.dir == AXI_WRITE &&
          tr.wid_q.size() != tr.data.size())
        `uvm_error("SRAM_BENCH", "monitor item missing per-beat WID info")
      if (ip_sb_cfg.state.pending_axi_txns != 0)
        `uvm_error("SRAM_BENCH", $sformatf("pending AXI txns=%0d after transactions",
                   ip_sb_cfg.state.pending_axi_txns))
    end
    // 4 single writes + 4 single reads + 1 burst write + 1 burst read = 10
    if (n_items != 10 || n_writes != 5 || n_reads != 5)
      `uvm_error("SRAM_BENCH", $sformatf(
        "monitor item counts unexpected: total=%0d wr=%0d rd=%0d",
        n_items, n_writes, n_reads))
    // EV-07: byte-addressable memory model must have checked written bytes
    if (ip_mem_model.bytes_written != 96)
      `uvm_error("SRAM_BENCH", $sformatf(
        "byte-addressable model written byte count=%0d expected 96",
        ip_mem_model.bytes_written))
    if (ip_mem_model.bytes_checked != 96)
      `uvm_error("SRAM_BENCH", $sformatf(
        "byte-addressable model checked byte count=%0d expected 96",
        ip_mem_model.bytes_checked))
    if (ip_mem_model.mismatches != 0)
      `uvm_error("SRAM_BENCH", $sformatf(
        "byte-addressable model reported %0d mismatches", ip_mem_model.mismatches))

    `uvm_info("SRAM_BENCH", $sformatf(
      "SRAM AXI bench PASS: monitor items=%0d (wr=%0d rd=%0d)",
      n_items, n_writes, n_reads), UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass
