// ============================================================================
// EV-04 protocol checker selftest
//   - drives the alternate AXI/APB interfaces (main DUT stays idle/reset)
//   - exercises AXI monitor, APB monitor and SVA modules with a positive and
//     negative matrix; expected reports are counted by a scoped report catcher
//     and the counts are checked per scenario. Unexpected errors are not
//     suppressed and fail the test normally.
// ============================================================================
class protocol_selftest_catcher extends uvm_report_catcher;
  bit          active;
  int unsigned counts[string];
  string       allowed[$];
  int unsigned unexpected_cnt;

  function new(string name = "protocol_selftest_catcher");
    super.new(name);
    active = 1'b0;
    unexpected_cnt = 0;
  endfunction

  function void start_expect();
    counts.delete();
    allowed.delete();
    unexpected_cnt = 0;
    active = 1'b1;
  endfunction

  function void allow(string id);
    allowed.push_back(id);
  endfunction

  function void stop_expect();
    active = 1'b0;
  endfunction

  function int unsigned get_count(string id);
    if (counts.exists(id)) return counts[id];
    return 0;
  endfunction

  virtual function action_e catch();
    if (active && get_severity() == UVM_ERROR) begin
      string id = get_id();
      bit ok = 1'b0;
      foreach (allowed[i])
        if (allowed[i] == id) ok = 1'b1;
      if (ok) begin
        if (!counts.exists(id)) counts[id] = 0;
        counts[id]++;
        set_severity(UVM_INFO);
        set_verbosity(UVM_NONE);
        set_message($sformatf("[EXPECTED_ERROR] id=%s %s", id, get_message()));
        return CAUGHT;
      end else begin
        unexpected_cnt++;
      end
    end
    return THROW;
  endfunction
endclass

class soc_protocol_selftest extends soc_base_test;
  `uvm_component_utils(soc_protocol_selftest)

  axi_agent     aux_axi_agt;
  apb_agent     aux_apb_agt;
  axi_agent_cfg aux_axi_cfg;
  apb_agent_cfg aux_apb_cfg;
  virtual axi_if alt_axi_vif;
  virtual apb_if alt_apb_vif;
  uvm_tlm_analysis_fifo #(axi_item) axi_fifo;
  uvm_tlm_analysis_fifo #(apb_item) apb_fifo;
  protocol_selftest_catcher catcher;

  function new(string name = "soc_protocol_selftest", uvm_component parent = null);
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
    if (!uvm_config_db#(virtual axi_if)::get(this, "", "axi_vif_alt", alt_axi_vif))
      `uvm_fatal("PROTO_SELFTEST", "axi_vif_alt not found in config_db")
    if (!uvm_config_db#(virtual apb_if)::get(this, "", "apb_vif_alt", alt_apb_vif))
      `uvm_fatal("PROTO_SELFTEST", "apb_vif_alt not found in config_db")
    aux_axi_cfg = axi_agent_cfg::type_id::create("aux_axi_cfg");
    aux_axi_cfg.vif = alt_axi_vif;
    uvm_config_db#(axi_agent_cfg)::set(this, "aux_axi_agt", "cfg", aux_axi_cfg);
    aux_axi_agt = axi_agent::type_id::create("aux_axi_agt", this);
    aux_apb_cfg = apb_agent_cfg::type_id::create("aux_apb_cfg");
    aux_apb_cfg.vif = alt_apb_vif;
    uvm_config_db#(apb_agent_cfg)::set(this, "aux_apb_agt", "cfg", aux_apb_cfg);
    aux_apb_agt = apb_agent::type_id::create("aux_apb_agt", this);
    axi_fifo    = new("axi_fifo", this);
    apb_fifo    = new("apb_fifo", this);
    catcher     = new("catcher");
    uvm_report_cb::add(null, catcher);
  endfunction

  function void connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    aux_axi_agt.mon.ap.connect(axi_fifo.analysis_export);
    aux_apb_agt.mon.ap.connect(apb_fifo.analysis_export);
  endfunction

  // --------------------------------------------------------------------------
  // Drive helpers (all called at a negedge)
  // --------------------------------------------------------------------------
  task tick();
    @(posedge alt_axi_vif.clk);
    @(negedge alt_axi_vif.clk);
  endtask

  task axi_idle(int unsigned n = 1);
    alt_axi_vif.arvalid = 1'b0; alt_axi_vif.arready = 1'b0;
    alt_axi_vif.awvalid = 1'b0; alt_axi_vif.awready = 1'b0;
    alt_axi_vif.wvalid  = 1'b0; alt_axi_vif.wready  = 1'b0;
    alt_axi_vif.bvalid  = 1'b0; alt_axi_vif.bready  = 1'b0;
    alt_axi_vif.rvalid  = 1'b0; alt_axi_vif.rready  = 1'b0;
    repeat (n) tick();
  endtask

  task axi_defaults();
    alt_axi_vif.araddr = '0; alt_axi_vif.arburst = '0; alt_axi_vif.arcache = '0;
    alt_axi_vif.arid = '0; alt_axi_vif.arlen = '0; alt_axi_vif.arlock = 1'b0;
    alt_axi_vif.arprot = '0; alt_axi_vif.arsize = '0; alt_axi_vif.arvalid = 1'b0;
    alt_axi_vif.arready = 1'b0;
    alt_axi_vif.awaddr = '0; alt_axi_vif.awburst = '0; alt_axi_vif.awcache = '0;
    alt_axi_vif.awid = '0; alt_axi_vif.awlen = '0; alt_axi_vif.awlock = 1'b0;
    alt_axi_vif.awprot = '0; alt_axi_vif.awsize = '0; alt_axi_vif.awvalid = 1'b0;
    alt_axi_vif.awready = 1'b0;
    alt_axi_vif.wdata = '0; alt_axi_vif.wid = '0; alt_axi_vif.wlast = 1'b0;
    alt_axi_vif.wstrb = '0; alt_axi_vif.wvalid = 1'b0; alt_axi_vif.wready = 1'b0;
    alt_axi_vif.bid = '0; alt_axi_vif.bresp = '0; alt_axi_vif.bvalid = 1'b0;
    alt_axi_vif.bready = 1'b0;
    alt_axi_vif.rdata = '0; alt_axi_vif.rid = '0; alt_axi_vif.rlast = 1'b0;
    alt_axi_vif.rresp = '0; alt_axi_vif.rvalid = 1'b0; alt_axi_vif.rready = 1'b0;
  endtask

  task apb_defaults();
    alt_apb_vif.psel = 1'b0; alt_apb_vif.penable = 1'b0;
    alt_apb_vif.pwrite = 1'b0; alt_apb_vif.paddr = '0;
    alt_apb_vif.pwdata = '0; alt_apb_vif.prdata = '0;
  endtask

  task axi_ar(bit [39:0] addr, bit [7:0] id, bit [7:0] len);
    alt_axi_vif.araddr = addr; alt_axi_vif.arid = id; alt_axi_vif.arlen = len;
    alt_axi_vif.arsize = 3'd4; alt_axi_vif.arburst = 2'b01;
    alt_axi_vif.arprot = '0; alt_axi_vif.arcache = '0; alt_axi_vif.arlock = 1'b0;
    alt_axi_vif.arvalid = 1'b1; alt_axi_vif.arready = 1'b1;
    tick();
    alt_axi_vif.arvalid = 1'b0; alt_axi_vif.arready = 1'b0;
  endtask

  task axi_r_beat(bit [7:0] id, bit [127:0] data, bit [1:0] resp, bit last);
    alt_axi_vif.rid = id; alt_axi_vif.rdata = data;
    alt_axi_vif.rresp = resp; alt_axi_vif.rlast = last;
    alt_axi_vif.rvalid = 1'b1; alt_axi_vif.rready = 1'b1;
    tick();
    alt_axi_vif.rvalid = 1'b0; alt_axi_vif.rready = 1'b0;
  endtask

  task axi_aw(bit [39:0] addr, bit [7:0] id, bit [7:0] len);
    alt_axi_vif.awaddr = addr; alt_axi_vif.awid = id; alt_axi_vif.awlen = len;
    alt_axi_vif.awsize = 3'd4; alt_axi_vif.awburst = 2'b01;
    alt_axi_vif.awprot = '0; alt_axi_vif.awcache = '0; alt_axi_vif.awlock = 1'b0;
    alt_axi_vif.awvalid = 1'b1; alt_axi_vif.awready = 1'b1;
    tick();
    alt_axi_vif.awvalid = 1'b0; alt_axi_vif.awready = 1'b0;
  endtask

  task axi_w_beat(bit [127:0] data, bit [15:0] strb, bit last, bit [7:0] wid);
    alt_axi_vif.wdata = data; alt_axi_vif.wstrb = strb;
    alt_axi_vif.wlast = last; alt_axi_vif.wid = wid;
    alt_axi_vif.wvalid = 1'b1; alt_axi_vif.wready = 1'b1;
    tick();
    alt_axi_vif.wvalid = 1'b0; alt_axi_vif.wready = 1'b0;
  endtask

  task axi_b(bit [7:0] bid, bit [1:0] resp);
    alt_axi_vif.bid = bid; alt_axi_vif.bresp = resp;
    alt_axi_vif.bvalid = 1'b1; alt_axi_vif.bready = 1'b1;
    tick();
    alt_axi_vif.bvalid = 1'b0; alt_axi_vif.bready = 1'b0;
  endtask

  task apb_drive(bit psel, bit penable, bit pwrite, bit [39:0] paddr,
                 bit [31:0] pwdata, bit [31:0] prdata);
    alt_apb_vif.psel = psel; alt_apb_vif.penable = penable;
    alt_apb_vif.pwrite = pwrite; alt_apb_vif.paddr = paddr;
    alt_apb_vif.pwdata = pwdata; alt_apb_vif.prdata = prdata;
    tick();
  endtask

  task flush_fifos();
    axi_item at;
    apb_item pt;
    while (axi_fifo.try_get(at)) ;
    while (apb_fifo.try_get(pt)) ;
  endtask

  task get_axi(output axi_item tr);
    int unsigned n = 0;
    tr = null;
    while (!axi_fifo.try_get(tr) && n < 20) begin
      tick();
      n++;
    end
    if (tr == null)
      `uvm_error("SELFTEST", "timeout waiting for axi_item")
  endtask

  task get_apb(output apb_item tr);
    int unsigned n = 0;
    tr = null;
    while (!apb_fifo.try_get(tr) && n < 20) begin
      tick();
      n++;
    end
    if (tr == null)
      `uvm_error("SELFTEST", "timeout waiting for apb_item")
  endtask

  function void check_one(string label, string id, int unsigned exp);
    int unsigned got = catcher.get_count(id);
    if (got != exp)
      `uvm_error("SELFTEST", $sformatf("%s: report %s count=%0d expected=%0d",
                 label, id, got, exp))
    else
      `uvm_info("PROTOCOL_SELFTEST", $sformatf("%s: %s count=%0d OK",
                label, id, got), UVM_LOW)
  endfunction

  function void check_no_unexpected(string label);
    if (catcher.unexpected_cnt != 0)
      `uvm_error("SELFTEST", $sformatf("%s: %0d unexpected UVM_ERROR(s)",
                 label, catcher.unexpected_cnt))
  endfunction

  // --------------------------------------------------------------------------
  // Scenarios
  // --------------------------------------------------------------------------
  task scenario_legal_axi();
    axi_item tr;
    flush_fifos();
    // Cross-ID out-of-order read return
    axi_ar(40'h0004_0000, 8'h01, 0);
    axi_ar(40'h0004_0010, 8'h02, 0);
    axi_r_beat(8'h02, 128'h2222, 2'b00, 1'b1);
    axi_r_beat(8'h01, 128'h1111, 2'b00, 1'b1);
    get_axi(tr);
    if (tr == null || tr.id != 8'h02 || !tr.complete || tr.canceled)
      `uvm_error("SELFTEST", "cross-ID out-of-order read item 1 mismatch")
    get_axi(tr);
    if (tr == null || tr.id != 8'h01 || !tr.complete || tr.data[0] != 128'h1111)
      `uvm_error("SELFTEST", "cross-ID out-of-order read item 2 mismatch")
    // AW and W decoupled: AW before W, then W before AW
    axi_aw(40'h0004_0100, 8'h03, 0);
    axi_idle(2);
    axi_w_beat(128'haaaa, 16'hffff, 1'b1, 8'h03);
    axi_b(8'h03, 2'b00);
    get_axi(tr);
    if (tr == null || tr.id != 8'h03 || !tr.complete)
      `uvm_error("SELFTEST", "AW-before-W item mismatch")
    axi_w_beat(128'hbbbb, 16'hffff, 1'b1, 8'h04);
    axi_idle(1);
    axi_aw(40'h0004_0200, 8'h04, 0);
    axi_b(8'h04, 2'b00);
    get_axi(tr);
    if (tr == null || tr.id != 8'h04 || !tr.complete ||
        tr.data[0] != 128'hbbbb || tr.last_q[0] != 1'b1)
      `uvm_error("SELFTEST", "W-before-AW item mismatch")
    // Legal stall: AR valid && !ready with stable payload
    alt_axi_vif.araddr = 40'h0004_0300; alt_axi_vif.arid = 8'h05;
    alt_axi_vif.arlen = 0; alt_axi_vif.arsize = 3'd4;
    alt_axi_vif.arburst = 2'b01; alt_axi_vif.arvalid = 1'b1;
    alt_axi_vif.arready = 1'b0;
    tick();
    tick();
    alt_axi_vif.arready = 1'b1;
    tick();
    alt_axi_vif.arvalid = 1'b0; alt_axi_vif.arready = 1'b0;
    axi_r_beat(8'h05, 128'h5555, 2'b00, 1'b1);
    get_axi(tr);
    if (tr == null || tr.id != 8'h05 || !tr.complete)
      `uvm_error("SELFTEST", "legal stall AR item mismatch")
    `uvm_info("PROTOCOL_SELFTEST", "legal AXI scenarios OK", UVM_LOW)
  endtask

  task scenario_legal_apb();
    apb_item tr;
    flush_fifos();
    apb_drive(1'b1, 1'b0, 1'b1, 40'h1001_1000, 32'h0000_012c, 32'h0);
    apb_drive(1'b1, 1'b1, 1'b1, 40'h1001_1000, 32'h0000_012c, 32'h0);
    apb_drive(1'b0, 1'b0, 1'b0, 40'h0, 32'h0, 32'h0);
    get_apb(tr);
    if (tr == null || !tr.complete || tr.canceled || !tr.write ||
        tr.addr != 40'h1001_1000 || tr.data != 32'h0000_012c)
      `uvm_error("SELFTEST", "legal APB transfer item mismatch")
    // Shared PENABLE with PSEL=0 (another slot) must not report timer-slot errors
    apb_drive(1'b0, 1'b1, 1'b1, 40'h1001_2000, 32'hdead_beef, 32'h0);
    apb_drive(1'b0, 1'b1, 1'b0, 40'h1001_2000, 32'h0, 32'h1234_5678);
    apb_drive(1'b0, 1'b0, 1'b0, 40'h0, 32'h0, 32'h0);
    if (apb_fifo.try_get(tr))
      `uvm_error("SELFTEST", "APB other-slot activity produced a timer item")
    `uvm_info("PROTOCOL_SELFTEST", "legal APB scenarios OK", UVM_LOW)
  endtask

  task scenario_axi_errors();
    axi_item tr;
    // Wrong RID + unknown RID recovery
    flush_fifos();
    catcher.start_expect(); catcher.allow("AXI_MON_RID");
    axi_ar(40'h0004_0400, 8'h06, 0);
    axi_r_beat(8'h07, 128'hdead, 2'b00, 1'b1);
    axi_r_beat(8'h06, 128'h6666, 2'b00, 1'b1);
    axi_idle(1);
    catcher.stop_expect();
    check_one("wrong RID", "AXI_MON_RID", 1);
    check_no_unexpected("wrong RID");
    flush_fifos();

    // Wrong BID + unknown BID recovery
    catcher.start_expect(); catcher.allow("AXI_MON_BID");
    axi_aw(40'h0004_0500, 8'h08, 0);
    axi_w_beat(128'h8888, 16'hffff, 1'b1, 8'h08);
    axi_b(8'h09, 2'b00);
    axi_b(8'h08, 2'b00);
    axi_idle(1);
    catcher.stop_expect();
    check_one("wrong BID", "AXI_MON_BID", 1);
    check_no_unexpected("wrong BID");
    flush_fifos();

    // Unsolicited R and B responses
    catcher.start_expect();
    catcher.allow("AXI_MON_RID"); catcher.allow("AXI_MON_BID");
    axi_r_beat(8'h0a, 128'h0, 2'b00, 1'b1);
    axi_b(8'h0b, 2'b00);
    axi_idle(1);
    catcher.stop_expect();
    check_one("unsolicited R", "AXI_MON_RID", 1);
    check_one("unsolicited B", "AXI_MON_BID", 1);
    check_no_unexpected("unsolicited R/B");

    // Early RLAST
    catcher.start_expect(); catcher.allow("AXI_MON_RLEN");
    axi_ar(40'h0004_0600, 8'h0c, 1);
    axi_r_beat(8'h0c, 128'hc1, 2'b00, 1'b1);
    axi_idle(1);
    catcher.stop_expect();
    check_one("early RLAST", "AXI_MON_RLEN", 1);
    check_no_unexpected("early RLAST");
    flush_fifos();

    // Missing/excess R beats
    catcher.start_expect(); catcher.allow("AXI_MON_RLEN");
    axi_ar(40'h0004_0700, 8'h0d, 0);
    axi_r_beat(8'h0d, 128'hd1, 2'b00, 1'b0);
    axi_r_beat(8'h0d, 128'hd2, 2'b00, 1'b1);
    axi_idle(1);
    catcher.stop_expect();
    check_one("missing/excess RLAST", "AXI_MON_RLEN", 1);
    check_no_unexpected("missing/excess RLAST");
    flush_fifos();

    // Early WLAST
    catcher.start_expect(); catcher.allow("AXI_MON_WLEN");
    axi_aw(40'h0004_0800, 8'h0e, 1);
    axi_w_beat(128'he1, 16'hffff, 1'b1, 8'h0e);
    axi_b(8'h0e, 2'b00);
    axi_idle(1);
    catcher.stop_expect();
    check_one("early WLAST", "AXI_MON_WLEN", 1);
    check_no_unexpected("early WLAST");
    flush_fifos();

    // Missing/excess W beats
    catcher.start_expect(); catcher.allow("AXI_MON_WLEN");
    axi_aw(40'h0004_0900, 8'h0f, 0);
    axi_w_beat(128'hf1, 16'hffff, 1'b0, 8'h0f);
    axi_w_beat(128'hf2, 16'hffff, 1'b1, 8'h0f);
    axi_b(8'h0f, 2'b00);
    axi_idle(1);
    catcher.stop_expect();
    check_one("missing/excess WLAST", "AXI_MON_WLEN", 1);
    check_no_unexpected("missing/excess WLAST");
    flush_fifos();

    // WID mismatch
    catcher.start_expect(); catcher.allow("AXI_MON_WID");
    axi_aw(40'h0004_0a00, 8'h10, 0);
    axi_w_beat(128'h1010, 16'hffff, 1'b1, 8'h77);
    axi_b(8'h10, 2'b00);
    axi_idle(1);
    catcher.stop_expect();
    check_one("WID mismatch", "AXI_MON_WID", 1);
    check_no_unexpected("WID mismatch");
    flush_fifos();

    // Middle-beat SLVERR retained even with OKAY last beat
    axi_ar(40'h0004_0b00, 8'h11, 2);
    axi_r_beat(8'h11, 128'h01, 2'b00, 1'b0);
    axi_r_beat(8'h11, 128'h02, 2'b10, 1'b0);
    axi_r_beat(8'h11, 128'h03, 2'b00, 1'b1);
    get_axi(tr);
    if (tr == null || tr.resp_q.size() != 3 ||
        tr.resp_q[0] != 2'b00 || tr.resp_q[1] != 2'b10 ||
        tr.resp_q[2] != 2'b00 || tr.resp != 2'b10)
      `uvm_error("SELFTEST", "middle-beat SLVERR was not retained in item")
    `uvm_info("PROTOCOL_SELFTEST", "AXI negative/response scenarios OK", UVM_LOW)
  endtask

  task scenario_axi_sva();
    // X/Z payload knownness: AR payload X + R data X
    catcher.start_expect();
    catcher.allow("AXI_MON_XZ"); catcher.allow("AXI_SVA");
    alt_axi_vif.araddr = 40'hx; alt_axi_vif.arid = 8'h00;
    alt_axi_vif.arlen = 0; alt_axi_vif.arsize = 3'd4;
    alt_axi_vif.arburst = 2'b01; alt_axi_vif.arprot = '0;
    alt_axi_vif.arcache = '0; alt_axi_vif.arlock = 1'b0;
    alt_axi_vif.arvalid = 1'b1; alt_axi_vif.arready = 1'b1;
    tick();
    alt_axi_vif.arvalid = 1'b0; alt_axi_vif.arready = 1'b0;
    axi_idle(1);
    // R data X: transaction remains pending until a legal completion beat
    axi_ar(40'h0004_0c00, 8'h12, 0);
    alt_axi_vif.rid = 8'h12; alt_axi_vif.rdata = 128'hx;
    alt_axi_vif.rresp = 2'b00; alt_axi_vif.rlast = 1'b1;
    alt_axi_vif.rvalid = 1'b1; alt_axi_vif.rready = 1'b1;
    tick();
    alt_axi_vif.rvalid = 1'b0; alt_axi_vif.rready = 1'b0;
    axi_r_beat(8'h12, 128'h1212, 2'b00, 1'b1);
    axi_idle(1);
    catcher.stop_expect();
    check_one("X/Z monitor", "AXI_MON_XZ", 2);
    check_one("X/Z SVA", "AXI_SVA", 2);
    check_no_unexpected("X/Z payload");
    flush_fifos();

    // Stall payload change (AR ID/ADDR change while VALID && !READY)
    catcher.start_expect(); catcher.allow("AXI_SVA");
    alt_axi_vif.araddr = 40'h0004_0d00; alt_axi_vif.arid = 8'h01;
    alt_axi_vif.arlen = 0; alt_axi_vif.arsize = 3'd4;
    alt_axi_vif.arburst = 2'b01; alt_axi_vif.arprot = '0;
    alt_axi_vif.arcache = '0; alt_axi_vif.arlock = 1'b0;
    alt_axi_vif.arvalid = 1'b1; alt_axi_vif.arready = 1'b0;
    tick();
    alt_axi_vif.araddr = 40'h0004_0d10; alt_axi_vif.arid = 8'h02;
    tick();
    alt_axi_vif.arready = 1'b1;
    tick();
    alt_axi_vif.arvalid = 1'b0; alt_axi_vif.arready = 1'b0;
    axi_r_beat(8'h02, 128'h2222, 2'b00, 1'b1);
    axi_idle(1);
    catcher.stop_expect();
    check_one("stall change SVA", "AXI_SVA", 1);
    check_no_unexpected("stall change");
    flush_fifos();
    `uvm_info("PROTOCOL_SELFTEST", "AXI SVA negative scenarios OK", UVM_LOW)
  endtask

  task scenario_apb_errors();
    apb_item tr;
    // Missing SETUP
    flush_fifos();
    catcher.start_expect(); catcher.allow("APB_MON_SETUP");
    apb_drive(1'b1, 1'b1, 1'b1, 40'h1001_1000, 32'h1, 32'h0);
    apb_drive(1'b0, 1'b0, 1'b0, 40'h0, 32'h0, 32'h0);
    catcher.stop_expect();
    check_one("APB missing SETUP", "APB_MON_SETUP", 1);
    check_no_unexpected("APB missing SETUP");
    flush_fifos();

    // Sustained ACCESS
    catcher.start_expect();
    catcher.allow("APB_MON_ACCESS"); catcher.allow("APB_SVA");
    apb_drive(1'b1, 1'b0, 1'b1, 40'h1001_1000, 32'h2, 32'h0);
    apb_drive(1'b1, 1'b1, 1'b1, 40'h1001_1000, 32'h2, 32'h0);
    apb_drive(1'b1, 1'b1, 1'b1, 40'h1001_1000, 32'h2, 32'h0);
    apb_drive(1'b0, 1'b0, 1'b0, 40'h0, 32'h0, 32'h0);
    catcher.stop_expect();
    check_one("APB sustained ACCESS monitor", "APB_MON_ACCESS", 1);
    check_one("APB sustained ACCESS SVA", "APB_SVA", 1);
    check_no_unexpected("APB sustained ACCESS");
    flush_fifos();

    // Payload change between SETUP and ACCESS
    catcher.start_expect();
    catcher.allow("APB_MON_PAYLOAD"); catcher.allow("APB_SVA");
    apb_drive(1'b1, 1'b0, 1'b1, 40'h1001_1000, 32'h3, 32'h0);
    apb_drive(1'b1, 1'b1, 1'b1, 40'h1001_1000, 32'h4, 32'h0);
    apb_drive(1'b0, 1'b0, 1'b0, 40'h0, 32'h0, 32'h0);
    catcher.stop_expect();
    check_one("APB payload monitor", "APB_MON_PAYLOAD", 1);
    check_one("APB payload SVA", "APB_SVA", 1);
    check_no_unexpected("APB payload change");
    flush_fifos();

    // SETUP aborted: PSEL dropped before ACCESS
    catcher.start_expect();
    catcher.allow("APB_MON_SETUP"); catcher.allow("APB_SVA");
    apb_drive(1'b1, 1'b0, 1'b1, 40'h1001_1000, 32'h5, 32'h0);
    apb_drive(1'b0, 1'b0, 1'b0, 40'h0, 32'h0, 32'h0);
    catcher.stop_expect();
    check_one("APB aborted SETUP monitor", "APB_MON_SETUP", 1);
    check_one("APB aborted SETUP SVA", "APB_SVA", 1);
    check_no_unexpected("APB aborted SETUP");
    flush_fifos();
    `uvm_info("PROTOCOL_SELFTEST", "APB negative scenarios OK", UVM_LOW)
  endtask

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    @(negedge alt_axi_vif.clk);
    axi_defaults();
    apb_defaults();
    scenario_legal_axi();
    scenario_legal_apb();
    scenario_axi_errors();
    scenario_axi_sva();
    scenario_apb_errors();
    axi_defaults();
    apb_defaults();
    axi_idle(2);
    `uvm_info("PROTOCOL_SELFTEST",
              "EV-04 protocol checker positive/negative matrix complete",
              UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass
