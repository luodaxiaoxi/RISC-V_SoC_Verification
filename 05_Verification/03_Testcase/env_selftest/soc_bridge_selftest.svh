// ============================================================================
// Bridge correlation checker selftest (EV-09)
//   Feeds synthetic AXI/APB pairs to soc_bridge_checker:
//     - positive write (AXI first) and read (APB first)
//     - fault injection: address, direction, data, lane/WSTRB, response,
//       epoch and unmatched transaction-count errors
// ============================================================================
class soc_bridge_selftest extends uvm_test;
  `uvm_component_utils(soc_bridge_selftest)

  soc_bridge_checker chk;
  protocol_selftest_catcher catcher;

  function new(string name = "soc_bridge_selftest", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    chk = soc_bridge_checker::type_id::create("chk", this);
    chk.enable = 1'b1;
    catcher = new("brg_catcher");
    uvm_report_cb::add(null, catcher);
  endfunction

  function axi_item mk_axi(axi_dir_e dir, bit [39:0] addr, bit [31:0] word);
    axi_item a = axi_item::type_id::create("a");
    int unsigned lane_base = addr[3:0];
    a.dir = dir; a.addr = addr; a.id = 8'h55; a.len = 0; a.size = 3'd2;
    a.burst = 2'b01; a.prot = 0; a.cache = 0; a.lock = 0;
    a.resp = 2'b00; a.complete = 1'b1; a.canceled = 1'b0; a.epoch = 0;
    a.data.push_back('0);
    for (int k = 0; k < 4; k++)
      a.data[0][(lane_base + k)*8 +: 8] = word[k*8 +: 8];
    if (dir == AXI_WRITE)
      a.strb.push_back(16'h000f << lane_base);
    return a;
  endfunction

  function apb_item mk_apb(bit [39:0] addr, bit write, bit [31:0] data);
    apb_item p = apb_item::type_id::create("p");
    p.addr = addr; p.write = write; p.data = data; p.resp = 2'b00;
    p.complete = 1'b1; p.canceled = 1'b0; p.epoch = 0;
    return p;
  endfunction

  function void begin_exp(string id);
    catcher.start_expect();
    catcher.allow(id);
  endfunction

  function void end_exp(string id, string tag);
    catcher.stop_expect();
    if (catcher.get_count(id) == 0)
      `uvm_error("BRG_SELFTEST", $sformatf(
        "%s: expected error %s was not reported", tag, id))
    if (catcher.unexpected_cnt != 0)
      `uvm_error("BRG_SELFTEST", $sformatf(
        "%s: %0d unexpected errors were reported", tag, catcher.unexpected_cnt))
  endfunction

  function void check_clean(string tag);
    if (chk.pending_count() != 0)
      `uvm_error("BRG_SELFTEST", {tag, ": pending queues not empty"})
    if (chk.mismatches != 0)
      `uvm_error("BRG_SELFTEST", {tag, ": unexpected mismatch count"})
  endfunction

  task run_phase(uvm_phase phase);
    bit [39:0] addr = SOC_TIMER_BASE + 40'h8;
    bit [39:0] addr_rd = SOC_TIMER_BASE + 40'h4;
    bit [31:0] word = 32'h1234_5678;
    axi_item a;
    apb_item p;

    phase.raise_objection(this);

    // ------------------------------------------------- positive write (AXI first)
    chk.reset_state();
    a = mk_axi(AXI_WRITE, addr, word);
    p = mk_apb(addr, 1'b1, word);
    chk.write_brg_axi(a);
    if (chk.matched_count != 0) `uvm_error("BRG_SELFTEST", "matched before APB write")
    chk.write_brg_apb(p);
    if (chk.matched_count != 1 || chk.mismatches != 0)
      `uvm_error("BRG_SELFTEST", "positive write did not match cleanly")
    check_clean("positive-write");

    // ------------------------------------ positive read (APB first, lane offset4)
    chk.reset_state();
    p = mk_apb(addr_rd, 1'b0, 32'hA5A5_5A5A);
    a = mk_axi(AXI_READ, addr_rd, 32'hA5A5_5A5A);
    chk.write_brg_apb(p);
    if (chk.matched_count != 0) `uvm_error("BRG_SELFTEST", "matched before AXI read")
    chk.write_brg_axi(a);
    if (chk.matched_count != 1 || chk.mismatches != 0)
      `uvm_error("BRG_SELFTEST", "positive read did not match cleanly")
    check_clean("positive-read");

    // ------------------------------------------------------ injected address error
    chk.reset_state();
    begin_exp("BRG_ADDR");
    chk.write_brg_axi(mk_axi(AXI_WRITE, addr, word));
    chk.write_brg_apb(mk_apb(addr + 4, 1'b1, word));
    end_exp("BRG_ADDR", "inject-address");
    if (chk.mismatches != 1) `uvm_error("BRG_SELFTEST", "address mismatch count != 1")

    // ---------------------------------------------------- injected direction error
    chk.reset_state();
    begin_exp("BRG_DIR");
    chk.write_brg_axi(mk_axi(AXI_WRITE, addr, word));
    chk.write_brg_apb(mk_apb(addr, 1'b0, word));
    chk.check_pending("selftest-direction");
    end_exp("BRG_DIR", "inject-direction");
    if (chk.mismatches != 1) `uvm_error("BRG_SELFTEST", "direction mismatch count != 1")
    if (chk.pending_count() != 0) `uvm_error("BRG_SELFTEST", "direction queues not cleared")

    // --------------------------------------------------------- injected data error
    chk.reset_state();
    begin_exp("BRG_DATA");
    chk.write_brg_axi(mk_axi(AXI_WRITE, addr, word));
    chk.write_brg_apb(mk_apb(addr, 1'b1, word ^ 32'h1));
    end_exp("BRG_DATA", "inject-write-data");
    if (chk.mismatches != 1) `uvm_error("BRG_SELFTEST", "write data mismatch count != 1")

    chk.reset_state();
    begin_exp("BRG_DATA");
    chk.write_brg_apb(mk_apb(addr_rd, 1'b0, 32'hCAFE_BABE));
    chk.write_brg_axi(mk_axi(AXI_READ, addr_rd, 32'hCAFE_BABF));
    end_exp("BRG_DATA", "inject-read-data");
    if (chk.mismatches != 1) `uvm_error("BRG_SELFTEST", "read data mismatch count != 1")

    // -------------------------------------------- injected lane/WSTRB error
    chk.reset_state();
    begin_exp("BRG_LANE");
    a = mk_axi(AXI_WRITE, addr, word);
    a.strb[0] = 16'h000f;                 // wrong lanes (addr needs lanes 8..11)
    chk.write_brg_axi(a);
    chk.write_brg_apb(mk_apb(addr, 1'b1, word));
    end_exp("BRG_LANE", "inject-wstrb-lane");
    if (chk.mismatches != 1) `uvm_error("BRG_SELFTEST", "lane mismatch count != 1")

    // ------------------------------------------------------ injected response error
    chk.reset_state();
    begin_exp("BRG_RESP");
    a = mk_axi(AXI_WRITE, addr, word);
    a.resp = 2'b10;
    chk.write_brg_axi(a);
    chk.write_brg_apb(mk_apb(addr, 1'b1, word));
    end_exp("BRG_RESP", "inject-response");
    if (chk.mismatches != 1) `uvm_error("BRG_SELFTEST", "response mismatch count != 1")

    // --------------------------------------------------------- injected epoch error
    chk.reset_state();
    begin_exp("BRG_EPOCH");
    a = mk_axi(AXI_WRITE, addr, word);
    p = mk_apb(addr, 1'b1, word);
    a.epoch = 1; p.epoch = 2;
    chk.write_brg_axi(a);
    chk.write_brg_apb(p);
    end_exp("BRG_EPOCH", "inject-epoch");
    if (chk.mismatches != 1) `uvm_error("BRG_SELFTEST", "epoch mismatch count != 1")

    // ------------------------------------------- injected missing-count error
    chk.reset_state();
    begin_exp("BRG_CNT");
    chk.write_brg_axi(mk_axi(AXI_WRITE, addr, word));
    chk.check_pending("selftest-missing-apb");
    end_exp("BRG_CNT", "inject-count");
    chk.reset_state();

    `uvm_info("BRG_SELFTEST",
      "Bridge checker selftest PASS (positive + addr/dir/data/lane/resp/epoch/count faults)", UVM_LOW)
    `uvm_info("SB_SUMMARY",
      "  BRG_SELFTEST: positive write/read and injected address/dir/data/lane/resp/epoch/count faults passed", UVM_LOW)
    `uvm_info("TEST_COMPLETE", "test=soc_bridge_selftest", UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass
