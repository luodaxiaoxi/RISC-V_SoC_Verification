// ============================================================================
// Standalone ROM AXI IP bench test (EV-10)
//   - active AXI driver/sequencer on independent ROM bench interface only
//   - verifies read of backdoor-loaded pattern and that writes do not modify ROM
// ============================================================================
class rom_axi_bench_seq extends uvm_sequence #(axi_item);
  `uvm_object_utils(rom_axi_bench_seq)

  localparam bit [127:0] ROM_PATTERN =
      128'h100f0e0d0c0b0a090807060504030201;
  int unsigned errors = 0;

  function new(string name = "rom_axi_bench_seq");
    super.new(name);
  endfunction

  task do_read(bit [39:0] addr, bit [7:0] id, output bit [127:0] data,
               output bit [1:0] resp);
    axi_item rd = axi_item::type_id::create("rd");
    start_item(rd);
    rd.dir = AXI_READ; rd.addr = addr; rd.id = id; rd.len = 0;
    rd.size = 3'd4; rd.burst = 2'b01; rd.prot = 3'b0;
    rd.cache = 4'b0; rd.lock = 1'b0;
    finish_item(rd);
    data = (rd.data.size() > 0) ? rd.data[0] : 128'hx;
    resp = rd.resp;
    if (!rd.complete) begin
      errors++;
      `uvm_error("ROM_SEQ", "read did not complete")
    end
  endtask

  virtual task body();
    bit [127:0] d0, d1;
    bit [1:0] r0, r1;
    axi_item wr;
    errors = 0;
    do_read(40'h0, 8'h30, d0, r0);
    if (d0 !== ROM_PATTERN || r0 != 2'b00) begin
      errors++;
      `uvm_error("ROM_SEQ", $sformatf("ROM read mismatch got=%032h exp=%032h resp=%0d",
                 d0, ROM_PATTERN, r0))
    end
    // Attempt a write; read-only model must not change stored pattern
    wr = axi_item::type_id::create("wr");
    start_item(wr);
    wr.dir = AXI_WRITE; wr.addr = 40'h0; wr.id = 8'h31; wr.len = 0;
    wr.size = 3'd4; wr.burst = 2'b01; wr.prot = 3'b0;
    wr.cache = 4'b0; wr.lock = 1'b0;
    wr.data.push_back(128'hdead_beef_cafe_f00d);
    wr.strb.push_back(16'hffff);
    finish_item(wr);
    if (!wr.complete) begin
      errors++;
      `uvm_error("ROM_SEQ", "write did not complete")
    end
    do_read(40'h0, 8'h32, d1, r1);
    if (d1 !== ROM_PATTERN) begin
      errors++;
      `uvm_error("ROM_SEQ", $sformatf("ROM modified by write got=%032h exp=%032h",
                 d1, ROM_PATTERN))
    end
  endtask
endclass

class soc_rom_axi_bench_test extends soc_base_test;
  `uvm_component_utils(soc_rom_axi_bench_test)

  axi_agent     ip_rom_agt;
  axi_agent_cfg ip_rom_cfg;
  virtual axi_if ip_rom_vif;
  virtual ip_ctrl_if ip_ctrl_vif;
  uvm_tlm_analysis_fifo #(axi_item) axi_fifo;
  soc_shared_state rom_state;

  function new(string name = "soc_rom_axi_bench_test",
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
    if (!uvm_config_db#(virtual axi_if)::get(this, "", "ip_axi_rom_vif", ip_rom_vif))
      `uvm_fatal("ROM_BENCH", "ip_axi_rom_vif not found in config_db")
    if (!uvm_config_db#(virtual ip_ctrl_if)::get(this, "", "ip_ctrl_vif", ip_ctrl_vif))
      `uvm_fatal("ROM_BENCH", "ip_ctrl_vif not found in config_db")
    rom_state = soc_shared_state::type_id::create("rom_state");
    ip_rom_cfg = axi_agent_cfg::type_id::create("ip_rom_cfg");
    ip_rom_cfg.vif = ip_rom_vif;
    ip_rom_cfg.active = UVM_ACTIVE;
    ip_rom_cfg.allow_active = 1'b1;
    ip_rom_cfg.state = rom_state;
    uvm_config_db#(axi_agent_cfg)::set(this, "ip_rom_agt", "cfg", ip_rom_cfg);
    ip_rom_agt = axi_agent::type_id::create("ip_rom_agt", this);
    axi_fifo = new("axi_fifo", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    ip_rom_agt.mon.ap.connect(axi_fifo.analysis_export);
    ip_rom_agt.mon.ap.connect(env.cov.axi_imp);
  endfunction

  task run_phase(uvm_phase phase);
    rom_axi_bench_seq seq;
    axi_item tr;
    int unsigned n_items = 0;
    phase.raise_objection(this);
    @(negedge ip_ctrl_vif.clk);
    ip_ctrl_vif.rst_n = 1'b1;
    repeat (4) @(posedge ip_ctrl_vif.clk);
    seq = rom_axi_bench_seq::type_id::create("seq");
    seq.start(ip_rom_agt.sqr);
    if (seq.errors != 0)
      `uvm_error("ROM_BENCH", $sformatf("ROM bench sequence errors=%0d", seq.errors))
    repeat (6) @(posedge ip_ctrl_vif.clk);
    while (axi_fifo.try_get(tr)) begin
      n_items++;
      if (!tr.complete || tr.canceled || tr.resp != 2'b00)
        `uvm_error("ROM_BENCH", $sformatf("monitor item bad: %s", tr.convert2string()))
    end
    if (n_items != 3)
      `uvm_error("ROM_BENCH", $sformatf("monitor items expected 3 got %0d", n_items))
    if (rom_state.pending_axi_txns != 0)
      `uvm_error("ROM_BENCH", $sformatf("pending AXI txns=%0d", rom_state.pending_axi_txns))
    `uvm_info("ROM_BENCH", $sformatf(
      "ROM AXI bench PASS: monitor items=%0d write-ignored check OK", n_items), UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass
