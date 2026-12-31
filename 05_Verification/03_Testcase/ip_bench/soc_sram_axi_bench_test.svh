class sram_misc_axi_seq extends uvm_sequence #(axi_item);
  `uvm_object_utils(sram_misc_axi_seq)

  bit [39:0] base_addr = 40'h0004_2000;
  int unsigned errors = 0;

  function new(string name = "sram_misc_axi_seq");
    super.new(name);
  endfunction

  task send_write(bit [39:0] addr, bit [2:0] size, bit [127:0] data,
                  bit [15:0] strb);
    axi_item wr = axi_item::type_id::create("wr");
    start_item(wr);
    wr.dir = AXI_WRITE; wr.addr = addr; wr.id = 8'h33; wr.len = 0;
    wr.size = size; wr.burst = 2'b01; wr.prot = 0; wr.cache = 0; wr.lock = 0;
    wr.data.push_back(data); wr.strb.push_back(strb);
    finish_item(wr);
    if (!wr.complete || wr.resp != 2'b00) begin
      errors++;
      `uvm_error("SRAM_SEQ", $sformatf("misc write failed addr=0x%0h resp=%0d",
                 addr, wr.resp))
    end
  endtask

  task send_read(bit [39:0] addr, bit [2:0] size, output bit [127:0] data);
    axi_item rd = axi_item::type_id::create("rd");
    start_item(rd);
    rd.dir = AXI_READ; rd.addr = addr; rd.id = 8'h34; rd.len = 0;
    rd.size = size; rd.burst = 2'b01; rd.prot = 0; rd.cache = 0; rd.lock = 0;
    finish_item(rd);
    if (!rd.complete || rd.resp != 2'b00 || rd.data.size() != 1) begin
      errors++;
      `uvm_error("SRAM_SEQ", $sformatf("misc read failed addr=0x%0h resp=%0d",
                 addr, rd.resp))
    end
    data = (rd.data.size() > 0) ? rd.data[0] : 128'hx;
  endtask

  virtual task body();
    bit [127:0] a_data, b_data, c_data, exp_data, got;
    bit [31:0]  word;
    bit [7:0]   byte_v;
    bit [15:0]  strb;
    int unsigned lane_base;

    errors = 0;
    // A: full 16-byte write at page boundary 0x42000
    for (int lane = 0; lane < 16; lane++)
      a_data[lane*8 +: 8] = 8'h10 + lane;
    send_write(base_addr, 3'd4, a_data, 16'hffff);

    // B: partial WSTRB (lanes 0..7 only) overwrites lower half
    b_data = a_data;
    for (int lane = 0; lane < 8; lane++)
      b_data[lane*8 +: 8] = 8'h80 + lane;
    send_write(base_addr, 3'd4, b_data, 16'h00ff);

    // Narrow word write at byte offset 0x08 (lane 8..11)
    lane_base = (base_addr + 4'h8) & 4'hf;
    word = 32'hCAFE_BABE;
    b_data = '0;
    for (int k = 0; k < 4; k++)
      b_data[(lane_base + k)*8 +: 8] = word[k*8 +: 8];
    strb = 16'h000f << lane_base;
    send_write(base_addr + 40'h8, 3'd2, b_data, strb);

    // Single byte write at page offset 0x03 (lane 3)
    lane_base = (base_addr + 4'h3) & 4'hf;
    b_data = '0;
    byte_v = 8'h5C;
    b_data[lane_base*8 +: 8] = byte_v;
    send_write(base_addr + 40'h3, 3'd0, b_data, 16'h1 << lane_base);

    // Halfword write at byte lanes 12..13 (size=1, lane offset=12)
    lane_base = (base_addr + 4'hc) & 4'hf;
    b_data = '0;
    b_data[(lane_base + 0)*8 +: 8] = 8'h77;
    b_data[(lane_base + 1)*8 +: 8] = 8'h88;
    send_write(base_addr + 40'hc, 3'd1, b_data, 16'h0003 << lane_base);

    // Initialize row 0x42010 fully (avoid X on untouched lanes in IP RAM),
    // then doubleword write at 16-byte aligned offset 0x10 (size=3, lanes 0..7)
    for (int lane = 0; lane < 16; lane++)
      b_data[lane*8 +: 8] = 8'h00 + lane;
    send_write(base_addr + 40'h10, 3'd4, b_data, 16'hffff);
    b_data = '0;
    for (int lane = 0; lane < 8; lane++)
      b_data[lane*8 +: 8] = 8'h60 + lane;
    send_write(base_addr + 40'h10, 3'd3, b_data, 16'h00ff);

    // Page-end 16-byte write at 0x42ff0 (ends exactly at 4KB boundary)
    for (int lane = 0; lane < 16; lane++)
      c_data[lane*8 +: 8] = 8'h30 + lane;
    send_write(base_addr + 40'h0ff0, 3'd4, c_data, 16'hffff);

    // Read back full beat and verify mixed partial/narrow/byte updates
    exp_data = a_data;
    for (int lane = 0; lane < 8; lane++)
      exp_data[lane*8 +: 8] = 8'h80 + lane;
    for (int k = 0; k < 4; k++)
      exp_data[(8 + k)*8 +: 8] = word[k*8 +: 8];
    exp_data[3*8 +: 8] = byte_v;
    exp_data[12*8 +: 8] = 8'h77;
    exp_data[13*8 +: 8] = 8'h88;
    send_read(base_addr, 3'd4, got);
    if (got !== exp_data) begin
      errors++;
      `uvm_error("SRAM_SEQ", $sformatf(
        "partial/narrow read mismatch got=0x%032h exp=0x%032h", got, exp_data))
    end

    // Narrow word read at lane offset 8
    send_read(base_addr + 40'h8, 3'd2, got);
    lane_base = (base_addr + 4'h8) & 4'hf;
    if (got[lane_base*8 +: 32] !== word) begin
      errors++;
      `uvm_error("SRAM_SEQ", $sformatf(
        "narrow word read mismatch got=0x%08h exp=0x%08h",
        got[lane_base*8 +: 32], word))
    end

    // Byte read at lane offset 3
    send_read(base_addr + 40'h3, 3'd0, got);
    lane_base = (base_addr + 4'h3) & 4'hf;
    if (got[lane_base*8 +: 8] !== byte_v) begin
      errors++;
      `uvm_error("SRAM_SEQ", $sformatf(
        "byte read mismatch got=0x%02h exp=0x%02h",
        got[lane_base*8 +: 8], byte_v))
    end

    // Halfword read at lane offset 12
    send_read(base_addr + 40'hc, 3'd1, got);
    lane_base = (base_addr + 4'hc) & 4'hf;
    if (got[lane_base*8 +: 16] !== 16'h8877) begin
      errors++;
      `uvm_error("SRAM_SEQ", $sformatf(
        "halfword read mismatch got=0x%04h exp=0x8877",
        got[lane_base*8 +: 16]))
    end

    // Doubleword read at lane offset 0
    send_read(base_addr + 40'h10, 3'd3, got);
    if (got[63:0] !== 64'h6766656463626160) begin
      errors++;
      `uvm_error("SRAM_SEQ", $sformatf(
        "doubleword read mismatch got=0x%016h exp=0x6766656463626160",
        got[63:0]))
    end

    // Page-end full read check
    send_read(base_addr + 40'h0ff0, 3'd4, got);
    if (got !== c_data) begin
      errors++;
      `uvm_error("SRAM_SEQ", $sformatf(
        "page-end read mismatch got=0x%032h exp=0x%032h", got, c_data))
    end
  endtask
endclass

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
    ip_axi_agt.mon.ap.connect(env.cov.axi_imp);
    ip_sb.cfg = ip_sb_cfg;
    ip_sb.state = ip_sb_cfg.state;
    ip_sb.ref_model = ip_ref_model;
    ip_sb.mem_model = ip_mem_model;
  endfunction

  task run_phase(uvm_phase phase);
    sram_rw_axi_seq rw_seq;
    sram_burst_axi_seq burst_seq;
    sram_misc_axi_seq misc_seq;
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

    misc_seq = sram_misc_axi_seq::type_id::create("misc_seq");
    misc_seq.start(ip_axi_agt.sqr);
    if (misc_seq.errors != 0)
      `uvm_error("SRAM_BENCH", $sformatf("misc sequence errors=%0d", misc_seq.errors))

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
    // 4 single +4 read +1 burst wr +1 burst rd +8 misc wr +6 misc rd = 24
    if (n_items != 24 || n_writes != 13 || n_reads != 11)
      `uvm_error("SRAM_BENCH", $sformatf(
        "monitor item counts unexpected: total=%0d wr=%0d rd=%0d",
        n_items, n_writes, n_reads))
    // EV-07: byte-addressable memory model must have checked written bytes
    if (ip_mem_model.bytes_written != 167)
      `uvm_error("SRAM_BENCH", $sformatf(
        "byte-addressable model written byte count=%0d expected 167",
        ip_mem_model.bytes_written))
    if (ip_mem_model.bytes_checked != 143)
      `uvm_error("SRAM_BENCH", $sformatf(
        "byte-addressable model checked byte count=%0d expected 143",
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
