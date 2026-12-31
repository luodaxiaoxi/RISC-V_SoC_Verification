// ============================================================================
// Standalone bridge/subsystem bench test (EV-10)
//   Active AXI master -> bridge_bench_harness (axi2ahb->ahb->ahb2apb->
//   apb_bridge->timer). Reuses active AXI agent, passive APB monitor,
//   timer RAL/predictor and SoC protocol semantics.
// ============================================================================
class bridge_bench_axi_seq extends uvm_sequence #(axi_item);
  `uvm_object_utils(bridge_bench_axi_seq)

  int unsigned errors = 0;

  function new(string name = "bridge_bench_axi_seq");
    super.new(name);
  endfunction

  task axi_write32(bit [39:0] addr, bit [31:0] data, bit [7:0] id);
    axi_item wr = axi_item::type_id::create("wr");
    int unsigned lane = (addr >> 2) & 3;
    bit [127:0] wdata = 128'h0;
    bit [15:0]  strb;
    wdata[lane*32 +: 32] = data;
    strb = 16'h000f << (lane * 4);
    start_item(wr);
    wr.dir = AXI_WRITE; wr.addr = addr; wr.id = id; wr.len = 0;
    wr.size = 3'd2; wr.burst = 2'b01; wr.prot = 3'b0;
    wr.cache = 4'b0; wr.lock = 1'b0;
    wr.data.push_back(wdata);
    wr.strb.push_back(strb);
    finish_item(wr);
    if (!wr.complete || wr.resp != 2'b00) begin
      errors++;
      `uvm_error("BRIDGE_SEQ", $sformatf("AXI write failed addr=0x%0h resp=%0d",
                 addr, wr.resp))
    end
  endtask

  task axi_read32(bit [39:0] addr, bit [7:0] id, output bit [31:0] data);
    axi_item rd = axi_item::type_id::create("rd");
    int unsigned lane = (addr >> 2) & 3;
    start_item(rd);
    rd.dir = AXI_READ; rd.addr = addr; rd.id = id; rd.len = 0;
    rd.size = 3'd2; rd.burst = 2'b01; rd.prot = 3'b0;
    rd.cache = 4'b0; rd.lock = 1'b0;
    finish_item(rd);
    data = (rd.data.size() > 0) ? rd.data[0][lane*32 +: 32] : 32'hx;
    if (!rd.complete || rd.resp != 2'b00) begin
      errors++;
      `uvm_error("BRIDGE_SEQ", $sformatf("AXI read failed addr=0x%0h resp=%0d",
                 addr, rd.resp))
    end
  endtask

  virtual task body();
    bit [31:0] rb;
    errors = 0;
    axi_write32(SOC_TIMER_BASE + TIMER1_LOAD_OFF, 32'h0000_012c, 8'h40);
    axi_write32(SOC_TIMER_BASE + TIMER1_CTRL_OFF, 32'h0000_0007, 8'h41);
    axi_read32(SOC_TIMER_BASE + TIMER1_LOAD_OFF, 8'h42, rb);
    if (rb !== 32'h0000_012c) begin
      errors++;
      `uvm_error("BRIDGE_SEQ", $sformatf("LOAD readback mismatch: 0x%08h", rb))
    end
    axi_read32(SOC_TIMER_BASE + TIMER1_CTRL_OFF, 8'h43, rb);
    if (rb[2:0] !== 3'b111) begin
      errors++;
      `uvm_error("BRIDGE_SEQ", $sformatf("CTRL readback mismatch: 0x%08h", rb))
    end
  endtask
endclass

class soc_bridge_bench_test extends soc_base_test;
  `uvm_component_utils(soc_bridge_bench_test)

  axi_agent     ip_axi_agt;
  axi_agent_cfg ip_axi_cfg;
  apb_agent     ip_apb_agt;
  apb_agent_cfg ip_apb_cfg;
  virtual axi_if ip_axi_vif;
  virtual apb_if ip_apb_vif;
  virtual ip_ctrl_if ip_ctrl_vif;
  uvm_tlm_analysis_fifo #(axi_item) axi_fifo;
  uvm_tlm_analysis_fifo #(apb_item) apb_fifo;

  timer_reg_block ip_regmodel;
  apb_reg_adapter ip_adapter;
  uvm_reg_predictor #(apb_item) ip_predictor;
  soc_bridge_checker ip_brg_chk;

  function new(string name = "soc_bridge_bench_test",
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
    if (!uvm_config_db#(virtual axi_if)::get(this, "", "ip_bridge_axi_vif", ip_axi_vif))
      `uvm_fatal("BRIDGE_BENCH", "ip_bridge_axi_vif not found in config_db")
    if (!uvm_config_db#(virtual apb_if)::get(this, "", "ip_bridge_apb_vif", ip_apb_vif))
      `uvm_fatal("BRIDGE_BENCH", "ip_bridge_apb_vif not found in config_db")
    if (!uvm_config_db#(virtual ip_ctrl_if)::get(this, "", "ip_ctrl_vif", ip_ctrl_vif))
      `uvm_fatal("BRIDGE_BENCH", "ip_ctrl_vif not found in config_db")

    ip_axi_cfg = axi_agent_cfg::type_id::create("ip_axi_cfg");
    ip_axi_cfg.vif = ip_axi_vif;
    ip_axi_cfg.active = UVM_ACTIVE;
    ip_axi_cfg.allow_active = 1'b1;
    uvm_config_db#(axi_agent_cfg)::set(this, "ip_axi_agt", "cfg", ip_axi_cfg);
    ip_axi_agt = axi_agent::type_id::create("ip_axi_agt", this);

    ip_apb_cfg = apb_agent_cfg::type_id::create("ip_apb_cfg");
    ip_apb_cfg.vif = ip_apb_vif;
    ip_apb_cfg.active = UVM_PASSIVE;
    uvm_config_db#(apb_agent_cfg)::set(this, "ip_apb_agt", "cfg", ip_apb_cfg);
    ip_apb_agt = apb_agent::type_id::create("ip_apb_agt", this);

    axi_fifo = new("axi_fifo", this);
    apb_fifo = new("apb_fifo", this);
    ip_regmodel = timer_reg_block::type_id::create("ip_regmodel");
    ip_regmodel.build();
    ip_adapter = apb_reg_adapter::type_id::create("ip_adapter");
    ip_predictor = new("ip_predictor", this);
    ip_brg_chk = soc_bridge_checker::type_id::create("ip_brg_chk", this);
    ip_brg_chk.enable = 1'b1;
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    ip_axi_agt.mon.ap.connect(axi_fifo.analysis_export);
    ip_apb_agt.mon.ap.connect(apb_fifo.analysis_export);
    ip_axi_agt.mon.ap.connect(env.cov.axi_imp);
    ip_apb_agt.mon.ap.connect(env.cov.apb_imp);
    ip_apb_agt.mon.ap.connect(ip_predictor.bus_in);
    ip_predictor.map = ip_regmodel.default_map;
    ip_predictor.adapter = ip_adapter;
    // EV-09: correlate upstream AXI against downstream APB timer slot
    ip_axi_agt.mon.ap.connect(ip_brg_chk.axi_imp);
    ip_apb_agt.mon.ap.connect(ip_brg_chk.apb_imp);
  endfunction

  task run_phase(uvm_phase phase);
    bridge_bench_axi_seq seq;
    axi_item at;
    apb_item pt;
    int unsigned n_axi = 0, n_apb = 0;
    phase.raise_objection(this);
    @(negedge ip_ctrl_vif.clk);
    ip_ctrl_vif.rst_n = 1'b1;
    repeat (4) @(posedge ip_ctrl_vif.clk);
    seq = bridge_bench_axi_seq::type_id::create("seq");
    seq.start(ip_axi_agt.sqr);
    if (seq.errors != 0)
      `uvm_error("BRIDGE_BENCH", $sformatf("bridge sequence errors=%0d", seq.errors))
    repeat (10) @(posedge ip_ctrl_vif.clk);
    while (axi_fifo.try_get(at)) begin
      n_axi++;
      if (!at.complete || at.canceled)
        `uvm_error("BRIDGE_BENCH", "AXI monitor item not complete")
    end
    while (apb_fifo.try_get(pt)) begin
      n_apb++;
      if (!pt.complete || pt.canceled)
        `uvm_error("BRIDGE_BENCH", "APB monitor item not complete")
    end
    if (n_axi != 4)
      `uvm_error("BRIDGE_BENCH", $sformatf("expected 4 AXI transactions got %0d", n_axi))
    if (n_apb != 4)
      `uvm_error("BRIDGE_BENCH", $sformatf("expected 4 APB timer transactions got %0d", n_apb))
    if (ip_regmodel.t1_load.get_mirrored_value() !== 32'h0000_012c)
      `uvm_error("BRIDGE_BENCH", "RAL load mirror mismatch after bridge traffic")
    // EV-09 bridge correlation check
    ip_brg_chk.check_pending("bridge_bench");
    if (ip_brg_chk.matched_count != 4 || ip_brg_chk.mismatches != 0)
      `uvm_error("BRIDGE_BENCH", $sformatf(
        "bridge checker matched=%0d mismatches=%0d expected 4/0",
        ip_brg_chk.matched_count, ip_brg_chk.mismatches))
    `uvm_info("BRIDGE_BENCH", $sformatf(
      "Bridge/subsystem bench PASS: AXI=%0d APB=%0d load_mirror=0x%08h",
      n_axi, n_apb, ip_regmodel.t1_load.get_mirrored_value()), UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass
