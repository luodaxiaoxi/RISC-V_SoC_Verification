// ============================================================================
// Completion protocol selftest (EV-06)
//   Feeds synthetic AXI writes to soc_status_monitor and verifies:
//     - old WB-magic data writes to SRAM are ignored
//     - malformed magic/version/status and incomplete WSTRB are rejected
//     - wrong test_id / wrong (stale) epoch are rejected
//     - valid PASS/FAIL completion words are accepted with exact metadata
//     - duplicate and conflicting completion words are rejected
//     - epoch roll-over clears duplicate tracking and stale epoch is rejected
// ============================================================================
class soc_completion_selftest extends uvm_test;
  `uvm_component_utils(soc_completion_selftest)

  soc_env_cfg              cfg;
  soc_shared_state         state;
  soc_status_monitor       status_mon;
  protocol_selftest_catcher catcher;

  function new(string name = "soc_completion_selftest", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg = soc_env_cfg::type_id::create("cfg");
    cfg.expected_test_id = 7;
    cfg.expect_fw_completion = 1'b1;
    state = cfg.state;
    state.epoch = 1;
    status_mon = soc_status_monitor::type_id::create("status_mon", this);
    status_mon.cfg   = cfg;
    status_mon.state = state;
    catcher = new("comp_catcher");
    uvm_report_cb::add(null, catcher);
  endfunction

  function bit [31:0] make_word(bit [3:0] magic, bit [7:0] test_id,
                                bit [7:0] epoch, bit [7:0] status,
                                bit [3:0] ver);
    return {magic, test_id, epoch, status, ver};
  endfunction

  function axi_item mk_wr(bit [39:0] addr, bit [31:0] data, bit [15:0] strb);
    axi_item tr = axi_item::type_id::create("tr");
    tr.dir   = AXI_WRITE;
    tr.addr  = addr;
    tr.len   = 0;
    tr.size  = 3'd2;
    tr.burst = 2'b01;
    tr.data.push_back({96'b0, data});
    tr.strb.push_back(strb);
    tr.complete = 1'b1;
    return tr;
  endfunction

  function void begin_exp(string id);
    catcher.start_expect();
    catcher.allow(id);
  endfunction

  function void end_exp(string id, string tag);
    catcher.stop_expect();
    if (catcher.get_count(id) == 0)
      `uvm_error("COMP_SELFTEST", $sformatf(
        "%s: expected error %s was not reported", tag, id))
    if (catcher.unexpected_cnt != 0)
      `uvm_error("COMP_SELFTEST", $sformatf(
        "%s: %0d unexpected errors were reported", tag, catcher.unexpected_cnt))
  endfunction

  function void expect_accept(bit pass, string tag);
    if (!state.fw_done)
      `uvm_error("COMP_SELFTEST", {tag, ": completion not recorded"})
    if (state.fw_pass !== pass)
      `uvm_error("COMP_SELFTEST", $sformatf(
        "%s: fw_pass=%0b expected %0b", tag, state.fw_pass, pass))
    if (state.fw_status_code !== (pass ? SOC_COMP_PASS : SOC_COMP_FAIL))
      `uvm_error("COMP_SELFTEST", $sformatf(
        "%s: status=0x%02h unexpected", tag, state.fw_status_code))
  endfunction

  task run_phase(uvm_phase phase);
    bit [31:0] w;
    bit [15:0] full_strb = 16'h000f;

    phase.raise_objection(this);

    // 1) Ordinary SRAM write with legacy WB magic value must be ignored.
    state.clear_completion();
    status_mon.write_status_axi(mk_wr(40'h0008_0000, SOC_PASS_MAGIC[31:0], full_strb));
    if (state.fw_done)
      `uvm_error("COMP_SELFTEST", "SRAM WB magic write was treated as completion")

    // 2) Malformed completion word (bad magic)
    state.clear_completion();
    begin_exp("STATUS_MON_FMT");
    status_mon.write_status_axi(mk_wr(SOC_MAILBOX_BASE,
      make_word(4'h3, 8'd7, 8'd1, SOC_COMP_PASS, SOC_COMP_VERSION), full_strb));
    end_exp("STATUS_MON_FMT", "bad-magic");
    if (!state.fw_done || state.fw_pass)
      `uvm_error("COMP_SELFTEST", "Malformed word did not mark test failed")

    // 2b) Malformed version/status and incomplete WSTRB
    state.clear_completion();
    begin_exp("STATUS_MON_FMT");
    status_mon.write_status_axi(mk_wr(SOC_MAILBOX_BASE,
      make_word(SOC_COMP_MAGIC, 8'd7, 8'd1, SOC_COMP_PASS, 4'h2), full_strb));
    end_exp("STATUS_MON_FMT", "bad-version");

    state.clear_completion();
    begin_exp("STATUS_MON_FMT");
    status_mon.write_status_axi(mk_wr(SOC_MAILBOX_BASE,
      make_word(SOC_COMP_MAGIC, 8'd7, 8'd1, 8'h00, SOC_COMP_VERSION), full_strb));
    end_exp("STATUS_MON_FMT", "bad-status");

    state.clear_completion();
    begin_exp("STATUS_MON_FMT");
    status_mon.write_status_axi(mk_wr(SOC_MAILBOX_BASE,
      make_word(SOC_COMP_MAGIC, 8'd7, 8'd1, SOC_COMP_PASS, SOC_COMP_VERSION), 16'h0003));
    end_exp("STATUS_MON_FMT", "incomplete-wstrb");

    // 3) Wrong test_id
    state.clear_completion();
    begin_exp("STATUS_MON_TESTID");
    status_mon.write_status_axi(mk_wr(SOC_MAILBOX_BASE,
      make_word(SOC_COMP_MAGIC, 8'd6, 8'd1, SOC_COMP_PASS, SOC_COMP_VERSION), full_strb));
    end_exp("STATUS_MON_TESTID", "wrong-test-id");

    // 4) Wrong epoch (current epoch=1, word says epoch=2)
    state.clear_completion();
    begin_exp("STATUS_MON_EPOCH");
    status_mon.write_status_axi(mk_wr(SOC_MAILBOX_BASE,
      make_word(SOC_COMP_MAGIC, 8'd7, 8'd2, SOC_COMP_PASS, SOC_COMP_VERSION), full_strb));
    end_exp("STATUS_MON_EPOCH", "wrong-epoch");

    // 5) Valid PASS completion accepted
    state.clear_completion();
    w = make_word(SOC_COMP_MAGIC, 8'd7, 8'd1, SOC_COMP_PASS, SOC_COMP_VERSION);
    status_mon.write_status_axi(mk_wr(SOC_MAILBOX_BASE, w, full_strb));
    expect_accept(1'b1, "valid-pass");
    if (state.fw_test_id != 7 || state.fw_epoch != 1)
      `uvm_error("COMP_SELFTEST", $sformatf(
        "Accepted metadata mismatch test_id=%0d epoch=%0d",
        state.fw_test_id, state.fw_epoch))
    if (status_mon.total_completions != 1)
      `uvm_error("COMP_SELFTEST", "total_completions count != 1 after valid PASS")

    // 6) Duplicate completion in same epoch rejected
    begin_exp("STATUS_MON_DUP");
    status_mon.write_status_axi(mk_wr(SOC_MAILBOX_BASE, w, full_strb));
    end_exp("STATUS_MON_DUP", "duplicate");

    // 7) Conflicting completion in same epoch rejected
    begin_exp("STATUS_MON_CONFLICT");
    status_mon.write_status_axi(mk_wr(SOC_MAILBOX_BASE,
      make_word(SOC_COMP_MAGIC, 8'd7, 8'd1, SOC_COMP_FAIL, SOC_COMP_VERSION), full_strb));
    end_exp("STATUS_MON_CONFLICT", "conflict");

    // 8) Reset/epoch roll-over: old epoch rejected, new epoch PASS accepted
    state.epoch = 2;
    state.clear_completion();
    begin_exp("STATUS_MON_EPOCH");
    status_mon.write_status_axi(mk_wr(SOC_MAILBOX_BASE, w, full_strb));
    end_exp("STATUS_MON_EPOCH", "stale-epoch-after-reset");

    w = make_word(SOC_COMP_MAGIC, 8'd7, 8'd2, SOC_COMP_PASS, SOC_COMP_VERSION);
    status_mon.write_status_axi(mk_wr(SOC_MAILBOX_BASE, w, full_strb));
    expect_accept(1'b1, "new-epoch-pass");
    if (state.fw_epoch != 2)
      `uvm_error("COMP_SELFTEST", "New epoch completion metadata mismatch")

    // 9) FAIL completion accepted promptly for the new epoch
    state.epoch = 3;
    state.clear_completion();
    w = make_word(SOC_COMP_MAGIC, 8'd7, 8'd3, SOC_COMP_FAIL, SOC_COMP_VERSION);
    status_mon.write_status_axi(mk_wr(SOC_MAILBOX_BASE, w, full_strb));
    expect_accept(1'b0, "valid-fail");
    if (!state.fw_fail)
      `uvm_error("COMP_SELFTEST", "fw_fail flag not set on FAIL completion")

    `uvm_info("COMP_SELFTEST",
      "Completion protocol selftest PASS (format/testid/epoch/dup/conflict/PASS/FAIL)", UVM_LOW)
    `uvm_info("SB_SUMMARY",
      "  COMP_SELFTEST: malformed/testid/epoch/dup/conflict/PASS/FAIL checks passed", UVM_LOW)
    `uvm_info("TEST_COMPLETE", "test=soc_completion_selftest", UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass
