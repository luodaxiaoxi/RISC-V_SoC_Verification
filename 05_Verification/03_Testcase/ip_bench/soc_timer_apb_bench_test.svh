// ============================================================================
// Standalone Timer APB IP bench test (EV-08/EV-10)
//   - drives ONLY the independent IP-bench APB interface/timer instance
//   - main SoC CPU stays in reset; no second driver on DUT-driven nets
//   - reuses apb_agent/monitor, timer_reg_block RAL, apb_reg_adapter and
//     soc_ref_model classes
//   - covers 4 channels, reset/RO/reserved-write, load=0/1/max, mode/enable,
//     mask/unmask, per-channel/global clear, clear under continuous event,
//     and timer reset while running
// ============================================================================
class apb_timer_bench_seq extends uvm_sequence #(apb_item);
  `uvm_object_utils(apb_timer_bench_seq)

  virtual apb_if      vif;
  virtual ip_ctrl_if  ctrl_vif;
  bit [39:0]          base = SOC_TIMER_BASE;
  int unsigned        errors;
  int unsigned        num_writes;
  int unsigned        num_reads;

  function new(string name = "apb_timer_bench_seq");
    super.new(name);
    errors = 0; num_writes = 0; num_reads = 0;
  endfunction

  function bit [39:0] ch_addr(int ch, int off);
    return base + (ch * 40'h14) + off;
  endfunction

  task write_reg(bit [39:0] addr, bit [31:0] data);
    apb_item req = apb_item::type_id::create("req");
    start_item(req);
    req.addr = addr; req.write = 1'b1; req.data = data;
    finish_item(req);
    num_writes++;
    if (!req.complete || req.resp != 2'b00) begin
      errors++;
      `uvm_error("TIMER_SEQ", $sformatf("APB write failed addr=0x%010h", addr))
    end
  endtask

  task read_reg(bit [39:0] addr, output bit [31:0] data);
    apb_item req = apb_item::type_id::create("req");
    start_item(req);
    req.addr = addr; req.write = 1'b0; req.data = 32'h0;
    finish_item(req);
    num_reads++;
    if (!req.complete || req.resp != 2'b00) begin
      errors++;
      `uvm_error("TIMER_SEQ", $sformatf("APB read failed addr=0x%010h", addr))
    end
    data = req.data;
  endtask

  task wait_clks(int unsigned n);
    repeat (n) @(posedge vif.clk);
  endtask

  function void expect_eq(bit [31:0] got, bit [31:0] exp, string tag);
    if (got !== exp) begin
      errors++;
      `uvm_error("TIMER_SEQ", $sformatf(
        "%s: got=0x%08h expected=0x%08h", tag, got, exp))
    end
  endfunction

  virtual task body();
    bit [31:0] d;
    bit [31:0] cur_a, cur_b;
    bit [31:0] loads[4];
    loads[0] = 32'h0012_3456;
    loads[1] = 32'h00ab_cdef;
    loads[2] = 32'h0055_aa55;
    loads[3] = 32'h00f0_0f00;

    // ------------------------------------------------------ 1) reset values
    for (int ch = 0; ch < 4; ch++) begin
      read_reg(ch_addr(ch, TIMER1_LOAD_OFF), d);
      expect_eq(d, 32'h0, $sformatf("reset LOAD ch%0d", ch + 1));
      read_reg(ch_addr(ch, TIMER1_CTRL_OFF), d);
      expect_eq(d, 32'h0, $sformatf("reset CTRL ch%0d", ch + 1));
      read_reg(ch_addr(ch, TIMER1_CUR_OFF), d);
      expect_eq(d, 32'hffff_ffff, $sformatf("reset CURRENT ch%0d", ch + 1));
      read_reg(ch_addr(ch, TIMER1_CLEAR_OFF), d);
      expect_eq(d, 32'h0, $sformatf("reset CLEAR ch%0d", ch + 1));
      read_reg(ch_addr(ch, TIMER1_STATUS_OFF), d);
      expect_eq(d, 32'h0, $sformatf("reset STATUS ch%0d", ch + 1));
    end
    read_reg(base + 40'hA0, d); expect_eq(d, 32'h0, "reset TIMER_INT summary");
    read_reg(base + 40'hA4, d); expect_eq(d, 32'h0, "reset CLEAR_ALL");
    read_reg(base + 40'hA8, d); expect_eq(d, 32'h0, "reset RAW_STATUS");

    // ------------------------------------- 2) channel map + RW + RO + reserved
    for (int ch = 0; ch < 4; ch++)
      write_reg(ch_addr(ch, TIMER1_LOAD_OFF), loads[ch]);
    for (int ch = 0; ch < 4; ch++) begin
      read_reg(ch_addr(ch, TIMER1_LOAD_OFF), d);
      expect_eq(d, loads[ch], $sformatf("LOAD readback ch%0d", ch + 1));
    end
    // CTRL reserved bits [31:3] are masked; only [2:0] implemented
    write_reg(ch_addr(0, TIMER1_CTRL_OFF), 32'hffff_ffff);
    read_reg(ch_addr(0, TIMER1_CTRL_OFF), d);
    expect_eq(d, 32'h0000_0007, "CTRL reserved-bit mask");
    write_reg(ch_addr(0, TIMER1_CTRL_OFF), 32'h0);
    read_reg(ch_addr(0, TIMER1_CTRL_OFF), d);
    expect_eq(d, 32'h0, "CTRL disable write");

    // RO registers ignore writes
    wait_clks(3);
    read_reg(ch_addr(0, TIMER1_CUR_OFF), cur_a);
    write_reg(ch_addr(0, TIMER1_CUR_OFF), 32'hdead_beef);
    read_reg(ch_addr(0, TIMER1_CUR_OFF), cur_b);
    if (cur_b !== cur_a || cur_b === 32'hdead_beef) begin
      errors++;
      `uvm_error("TIMER_SEQ", $sformatf(
        "RO CURRENT write was not ignored: before=0x%08h after=0x%08h",
        cur_a, cur_b))
    end
    write_reg(ch_addr(0, TIMER1_STATUS_OFF), 32'hffff_ffff);
    read_reg(ch_addr(0, TIMER1_STATUS_OFF), d);
    expect_eq(d, 32'h0, "RO STATUS ignores write");
    write_reg(ch_addr(0, TIMER1_CLEAR_OFF), 32'hffff_ffff);
    read_reg(ch_addr(0, TIMER1_CLEAR_OFF), d);
    expect_eq(d, 32'h0, "RO CLEAR write/read returns 0");
    // RO write-ignore checks on remaining channels and global clear-all
    for (int ch = 1; ch < 4; ch++) begin
      write_reg(ch_addr(ch, TIMER1_CUR_OFF), 32'hdead_beef);
      read_reg(ch_addr(ch, TIMER1_CUR_OFF), d);
      expect_eq(d, 32'hffff_ffff, $sformatf("RO CURRENT ch%0d ignores write", ch + 1));
      write_reg(ch_addr(ch, TIMER1_STATUS_OFF), 32'hffff_ffff);
      read_reg(ch_addr(ch, TIMER1_STATUS_OFF), d);
      expect_eq(d, 32'h0, $sformatf("RO STATUS ch%0d ignores write", ch + 1));
      write_reg(ch_addr(ch, TIMER1_CLEAR_OFF), 32'hffff_ffff);
      read_reg(ch_addr(ch, TIMER1_CLEAR_OFF), d);
      expect_eq(d, 32'h0, $sformatf("RO CLEAR ch%0d write/read returns 0", ch + 1));
    end
    write_reg(base + 40'hA0, 32'hffff_ffff);
    read_reg(base + 40'hA0, d); expect_eq(d, 32'h0, "global summary ignores write");
    write_reg(base + 40'hA4, 32'hffff_ffff);
    read_reg(base + 40'hA4, d); expect_eq(d, 32'h0, "global clear-all ignores write");
    write_reg(base + 40'hA8, 32'hffff_ffff);
    read_reg(base + 40'hA8, d); expect_eq(d, 32'h0, "global raw ignores write");

    // ------------------------------------------------- 3) mode 0 / mode 1
    // ch2: mode0 (reload 0xffffffff) counts down from max, not LOAD
    write_reg(ch_addr(1, TIMER1_LOAD_OFF), 32'h0000_1234);
    write_reg(ch_addr(1, TIMER1_CTRL_OFF), 32'h1);       // enable, mode0
    wait_clks(20);
    read_reg(ch_addr(1, TIMER1_CUR_OFF), d);
    if (d < 32'hffff_0000) begin
      errors++;
      `uvm_error("TIMER_SEQ", $sformatf(
        "mode0 did not reload 0xffffffff: current=0x%08h", d))
    end
    // disable holds counter
    write_reg(ch_addr(1, TIMER1_CTRL_OFF), 32'h0);
    wait_clks(3);
    read_reg(ch_addr(1, TIMER1_CUR_OFF), cur_a);
    wait_clks(8);
    read_reg(ch_addr(1, TIMER1_CUR_OFF), cur_b);
    expect_eq(cur_b, cur_a, "disabled counter holds value");

    // ch2: mode1 loads LOAD value
    write_reg(ch_addr(1, TIMER1_LOAD_OFF), 32'h0002_0000);
    write_reg(ch_addr(1, TIMER1_CTRL_OFF), 32'h3);       // enable, mode1
    wait_clks(10);
    read_reg(ch_addr(1, TIMER1_CUR_OFF), d);
    if (d > 32'h0002_0000 || d < 32'h0001_f000) begin
      errors++;
      `uvm_error("TIMER_SEQ", $sformatf(
        "mode1 current not loaded from LOAD: current=0x%08h", d))
    end
    write_reg(ch_addr(1, TIMER1_CTRL_OFF), 32'h0);
    wait_clks(4);

    // ch1: load = max value
    write_reg(ch_addr(0, TIMER1_LOAD_OFF), 32'hffff_ffff);
    write_reg(ch_addr(0, TIMER1_CTRL_OFF), 32'h3);
    wait_clks(8);
    read_reg(ch_addr(0, TIMER1_CUR_OFF), d);
    if (d < 32'hffff_0000) begin
      errors++;
      `uvm_error("TIMER_SEQ", $sformatf(
        "LOAD=max mode1 current unexpected: 0x%08h", d))
    end
    write_reg(ch_addr(0, TIMER1_CTRL_OFF), 32'h0);
    wait_clks(4);

    // ------------------------- 4) raw/mask/summary/clear for all 4 channels
    for (int ch = 0; ch < 4; ch++) begin
      write_reg(ch_addr(ch, TIMER1_LOAD_OFF), 32'd20);
      write_reg(ch_addr(ch, TIMER1_CTRL_OFF), 32'h7);    // en|mode|int_mask
    end
    wait_clks(80);
    read_reg(base + 40'hA8, d); expect_eq(d, 32'h0000_000f, "all raw set");
    read_reg(base + 40'hA0, d); expect_eq(d, 32'h0, "masked summary=0");
    for (int ch = 0; ch < 4; ch++) begin
      read_reg(ch_addr(ch, TIMER1_STATUS_OFF), d);
      expect_eq(d, 32'h0, $sformatf("masked STATUS ch%0d=0", ch + 1));
    end
    // unmask one channel at a time; raw remains pending
    for (int ch = 0; ch < 4; ch++) begin
      bit [31:0] exp_mask = (32'h1 << (ch + 1)) - 1;
      write_reg(ch_addr(ch, TIMER1_CTRL_OFF), 32'h3);    // en|mode, allowed
      wait_clks(3);
      read_reg(ch_addr(ch, TIMER1_STATUS_OFF), d);
      expect_eq(d, 32'h1, $sformatf("unmasked STATUS ch%0d=1", ch + 1));
      read_reg(base + 40'hA0, d);
      expect_eq(d, exp_mask, $sformatf("summary after unmask ch%0d", ch + 1));
    end
    // stop future events while keeping raw pending: reload large values
    for (int ch = 0; ch < 4; ch++)
      write_reg(ch_addr(ch, TIMER1_LOAD_OFF), 32'h0010_0000);
    wait_clks(100);
    read_reg(base + 40'hA8, d); expect_eq(d, 32'hf, "raw persists with large reload");

    // per-channel clear only clears selected bit
    read_reg(ch_addr(0, TIMER1_CLEAR_OFF), d);
    expect_eq(d, 32'h0, "CLEAR read returns 0");
    wait_clks(3);
    read_reg(base + 40'hA8, d); expect_eq(d, 32'he, "ch1 clear clears only bit0");
    read_reg(base + 40'hA0, d); expect_eq(d, 32'he, "summary after ch1 clear");
    read_reg(ch_addr(0, TIMER1_STATUS_OFF), d);
    expect_eq(d, 32'h0, "ch1 STATUS cleared");

    // global clear clears all remaining raw bits
    read_reg(base + 40'hA4, d);
    expect_eq(d, 32'h0, "CLEAR_ALL read returns 0");
    wait_clks(3);
    read_reg(base + 40'hA8, d); expect_eq(d, 32'h0, "CLEAR_ALL clears raw");
    read_reg(base + 40'hA0, d); expect_eq(d, 32'h0, "CLEAR_ALL clears summary");
    for (int ch = 0; ch < 4; ch++) begin
      read_reg(ch_addr(ch, TIMER1_STATUS_OFF), d);
      expect_eq(d, 32'h0, $sformatf("STATUS ch%0d cleared", ch + 1));
      write_reg(ch_addr(ch, TIMER1_CTRL_OFF), 32'h0);
    end
    wait_clks(4);

    // ------------------------------ 5) mask/unmask re-test on ch4, load=1
    write_reg(ch_addr(3, TIMER1_LOAD_OFF), 32'h1);
    write_reg(ch_addr(3, TIMER1_CTRL_OFF), 32'h7);       // mask=1
    wait_clks(30);
    read_reg(base + 40'hA8, d); expect_eq(d, 32'h8, "ch4 raw set (load=1)");
    read_reg(ch_addr(3, TIMER1_STATUS_OFF), d);
    expect_eq(d, 32'h0, "ch4 masked status=0");
    read_reg(base + 40'hA0, d); expect_eq(d, 32'h0, "ch4 masked summary=0");
    write_reg(ch_addr(3, TIMER1_CTRL_OFF), 32'h3);       // unmask
    wait_clks(3);
    read_reg(ch_addr(3, TIMER1_STATUS_OFF), d);
    expect_eq(d, 32'h1, "ch4 unmasked status=1");
    read_reg(base + 40'hA0, d); expect_eq(d, 32'h8, "ch4 unmasked summary=8");
    write_reg(ch_addr(3, TIMER1_CTRL_OFF), 32'h7);       // mask again
    wait_clks(2);
    read_reg(ch_addr(3, TIMER1_STATUS_OFF), d);
    expect_eq(d, 32'h0, "ch4 re-masked status=0");
    write_reg(ch_addr(3, TIMER1_CTRL_OFF), 32'h0);
    wait_clks(4);

    // ------------------------- 6) load=0 + CLEAR under continuous event
    // load=0 keeps counter at zero/reload; raw is under repeated event.
    // Reading CLEAR must return 0 and raw must remain pending (event wins).
    write_reg(ch_addr(2, TIMER1_LOAD_OFF), 32'h0);
    write_reg(ch_addr(2, TIMER1_CTRL_OFF), 32'h3);
    wait_clks(30);
    read_reg(base + 40'hA8, d);
    if ((d & 32'h4) == 0) begin
      errors++;
      `uvm_error("TIMER_SEQ", $sformatf("load=0 ch3 raw not set: raw=0x%08h", d))
    end
    read_reg(ch_addr(2, TIMER1_CLEAR_OFF), d);
    expect_eq(d, 32'h0, "load=0 CLEAR returns 0");
    wait_clks(3);
    read_reg(base + 40'hA8, d);
    if ((d & 32'h4) == 0) begin
      errors++;
      `uvm_error("TIMER_SEQ", $sformatf(
        "clear vs continuous event: raw lost bit2 raw=0x%08h", d))
    end
    write_reg(ch_addr(2, TIMER1_CTRL_OFF), 32'h0);
    wait_clks(4);
    read_reg(base + 40'hA8, d);
    expect_eq(d, 32'h0, "disable clears raw");

    // ------------------------------------------ 7) reset while timer running
    write_reg(ch_addr(0, TIMER1_LOAD_OFF), 32'h0010_0000);
    write_reg(ch_addr(0, TIMER1_CTRL_OFF), 32'h3);
    wait_clks(8);
    if (ctrl_vif != null) begin
      @(negedge ctrl_vif.clk);
      ctrl_vif.rst_n = 1'b0;
      repeat (5) @(posedge ctrl_vif.clk);
      @(negedge ctrl_vif.clk);
      ctrl_vif.rst_n = 1'b1;
      repeat (4) @(posedge ctrl_vif.clk);
    end
    for (int ch = 0; ch < 4; ch++) begin
      read_reg(ch_addr(ch, TIMER1_LOAD_OFF), d);
      expect_eq(d, 32'h0, $sformatf("post-reset LOAD ch%0d", ch + 1));
      read_reg(ch_addr(ch, TIMER1_CTRL_OFF), d);
      expect_eq(d, 32'h0, $sformatf("post-reset CTRL ch%0d", ch + 1));
      read_reg(ch_addr(ch, TIMER1_CUR_OFF), d);
      expect_eq(d, 32'hffff_ffff, $sformatf("post-reset CURRENT ch%0d", ch + 1));
      read_reg(ch_addr(ch, TIMER1_STATUS_OFF), d);
      expect_eq(d, 32'h0, $sformatf("post-reset STATUS ch%0d", ch + 1));
    end
    read_reg(base + 40'hA8, d); expect_eq(d, 32'h0, "post-reset raw");
    read_reg(base + 40'hA0, d); expect_eq(d, 32'h0, "post-reset summary");
  endtask
endclass

class soc_timer_apb_bench_test extends soc_base_test;
  `uvm_component_utils(soc_timer_apb_bench_test)

  apb_agent     ip_apb_agt;
  apb_agent_cfg ip_apb_cfg;
  virtual apb_if ip_vif;
  virtual ip_ctrl_if ip_ctrl_vif;
  uvm_tlm_analysis_fifo #(apb_item) apb_fifo;

  timer_reg_block ip_regmodel;
  apb_reg_adapter ip_adapter;
  uvm_reg_predictor #(apb_item) ip_predictor;
  soc_shared_state ip_state;

  function new(string name = "soc_timer_apb_bench_test",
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
    if (!uvm_config_db#(virtual apb_if)::get(this, "", "ip_apb_vif", ip_vif))
      `uvm_fatal("TIMER_BENCH", "ip_apb_vif not found in config_db")
    if (!uvm_config_db#(virtual ip_ctrl_if)::get(this, "", "ip_ctrl_vif", ip_ctrl_vif))
      `uvm_fatal("TIMER_BENCH", "ip_ctrl_vif not found in config_db")
    ip_state = soc_shared_state::type_id::create("ip_state");
    ip_apb_cfg = apb_agent_cfg::type_id::create("ip_apb_cfg");
    ip_apb_cfg.vif = ip_vif;
    ip_apb_cfg.active = UVM_ACTIVE;
    ip_apb_cfg.allow_active = 1'b1;
    ip_apb_cfg.state = ip_state;
    uvm_config_db#(apb_agent_cfg)::set(this, "ip_apb_agt", "cfg", ip_apb_cfg);
    ip_apb_agt = apb_agent::type_id::create("ip_apb_agt", this);
    apb_fifo = new("apb_fifo", this);

    ip_regmodel = timer_reg_block::type_id::create("ip_regmodel");
    ip_regmodel.build();
    ip_adapter = apb_reg_adapter::type_id::create("ip_adapter");
    ip_predictor = new("ip_predictor", this);

    // RAL model accuracy sanity checks (EV-08)
    if (ip_regmodel.t1_cur.get_reset() !== 32'hffff_ffff)
      `uvm_error("TIMER_BENCH", "RAL CURRENT reset value mismatch")
    if (ip_regmodel.t1_ctrl.get_reset() !== 32'h0)
      `uvm_error("TIMER_BENCH", "RAL CTRL reset value mismatch")
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    ip_apb_agt.mon.ap.connect(apb_fifo.analysis_export);
    ip_apb_agt.mon.ap.connect(ip_predictor.bus_in);
    ip_apb_agt.mon.ap.connect(env.cov.apb_imp);
    ip_predictor.map = ip_regmodel.default_map;
    ip_predictor.adapter = ip_adapter;
  endfunction

  task run_phase(uvm_phase phase);
    apb_timer_bench_seq seq;
    apb_item tr;
    int unsigned n_items = 0;
    int unsigned n_writes = 0;
    int unsigned n_reads = 0;

    phase.raise_objection(this);
    @(negedge ip_ctrl_vif.clk);
    ip_ctrl_vif.rst_n = 1'b1;
    repeat (4) @(posedge ip_ctrl_vif.clk);

    seq = apb_timer_bench_seq::type_id::create("seq");
    seq.vif = ip_vif;
    seq.ctrl_vif = ip_ctrl_vif;
    seq.start(ip_apb_agt.sqr);
    repeat (4) @(posedge ip_ctrl_vif.clk);

    if (seq.errors != 0)
      `uvm_error("TIMER_BENCH", $sformatf("timer sequence errors=%0d", seq.errors))

    // Verify monitor-observed transactions (not just driver/sequence state)
    while (apb_fifo.try_get(tr)) begin
      n_items++;
      if (!tr.complete || tr.canceled)
        `uvm_error("TIMER_BENCH", "monitor item not complete")
      if (tr.write) n_writes++; else n_reads++;
    end
    if (n_items != (seq.num_writes + seq.num_reads))
      `uvm_error("TIMER_BENCH", $sformatf(
        "monitor item count %0d != sequence count %0d",
        n_items, seq.num_writes + seq.num_reads))
    if (n_items == 0 || n_writes != seq.num_writes || n_reads != seq.num_reads)
      `uvm_error("TIMER_BENCH", $sformatf(
        "monitor item counts unexpected: total=%0d wr=%0d rd=%0d",
        n_items, n_writes, n_reads))
    if (ip_state.pending_apb_txns != 0)
      `uvm_error("TIMER_BENCH", $sformatf(
        "pending APB txns=%0d", ip_state.pending_apb_txns))

    // RAL passive predictor mirror reflects post-reset observed traffic
    if (ip_regmodel.t1_load.get_mirrored_value() !== 32'h0)
      `uvm_error("TIMER_BENCH", $sformatf("RAL load mirror mismatch: 0x%08h",
                 ip_regmodel.t1_load.get_mirrored_value()))
    if (ip_regmodel.t1_cur.get_mirrored_value() !== 32'hffff_ffff)
      `uvm_error("TIMER_BENCH", $sformatf("RAL current mirror mismatch: 0x%08h",
                 ip_regmodel.t1_cur.get_mirrored_value()))

    `uvm_info("TIMER_BENCH", $sformatf(
      "Timer APB bench PASS: items=%0d wr=%0d rd=%0d",
      n_items, n_writes, n_reads), UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass
