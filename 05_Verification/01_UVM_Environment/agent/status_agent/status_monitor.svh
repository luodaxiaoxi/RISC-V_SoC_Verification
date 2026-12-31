// ============================================================================
// Completion status monitor (EV-06)
//   Observes AXI writes to the dedicated APB mailbox (PS3 @ 0x1001_6000,
//   offset 0x00) and validates the firmware completion record:
//     [31:28] magic 4'hC, [27:20] test_id, [19:12] epoch,
//     [11:4] status (0x5A PASS / 0xA5 FAIL), [3:0] version 4'h1.
//   Rejects malformed, wrong-test, stale/wrong-epoch, duplicate or conflicting
//   completions. Ordinary SRAM data (including old WB magic values) is ignored.
// ============================================================================
`uvm_analysis_imp_decl(_status_axi)

class soc_status_monitor extends uvm_component;
  `uvm_component_utils(soc_status_monitor)

  uvm_analysis_imp_status_axi #(axi_item, soc_status_monitor) axi_imp;

  soc_env_cfg      cfg;
  soc_shared_state state;

  bit          seen_this_epoch;
  int unsigned tracked_epoch;
  bit          last_pass;
  int unsigned last_test_id;
  int unsigned total_completions;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    axi_imp = new("axi_imp", this);
    seen_this_epoch = 1'b0;
    tracked_epoch = 32'hffff_ffff;
    total_completions = 0;
  endfunction

  function bit check_epoch_tracking();
    if (state == null) return 1'b0;
    if (state.epoch != tracked_epoch) begin
      tracked_epoch = state.epoch;
      seen_this_epoch = 1'b0;
    end
    return 1'b1;
  endfunction

  function void write_status_axi(axi_item tr);
    bit [31:0] w;
    bit [3:0]  magic, ver;
    bit [7:0]  test_id, epoch, status;
    if (tr == null || cfg == null || state == null) return;
    if (tr.dir != AXI_WRITE) return;
    if (tr.addr !== SOC_MAILBOX_BASE) return;
    if (tr.data.size() == 0) begin
      `uvm_error("STATUS_MON_FMT", "Mailbox write has no data beat")
      state.mark_fw_done(1'b0);
      return;
    end
    if (tr.strb.size() == 0 || (tr.strb[0][3:0] != 4'hf)) begin
      `uvm_error("STATUS_MON_FMT", $sformatf(
        "Mailbox write incomplete WSTRB=0x%04h", (tr.strb.size() > 0) ? tr.strb[0] : 16'h0))
      state.mark_fw_done(1'b0);
      return;
    end
    w = tr.data[0][31:0];
    magic   = w[31:28];
    test_id = w[27:20];
    epoch   = w[19:12];
    status  = w[11:4];
    ver     = w[3:0];

    void'(check_epoch_tracking());

    if (magic != SOC_COMP_MAGIC || ver != SOC_COMP_VERSION ||
        (status != SOC_COMP_PASS && status != SOC_COMP_FAIL)) begin
      `uvm_error("STATUS_MON_FMT", $sformatf(
        "Malformed completion word=0x%08h magic=0x%0h ver=0x%0h status=0x%02h",
        w, magic, ver, status))
      state.mark_fw_done(1'b0);
      return;
    end

    if (test_id != cfg.expected_test_id[7:0]) begin
      `uvm_error("STATUS_MON_TESTID", $sformatf(
        "Completion test_id=%0d mismatches expected test_id=%0d",
        test_id, cfg.expected_test_id))
      state.mark_fw_done(1'b0);
      return;
    end

    if (epoch != state.epoch[7:0]) begin
      `uvm_error("STATUS_MON_EPOCH", $sformatf(
        "Completion epoch=%0d mismatches current epoch=%0d (stale/wrong epoch)",
        epoch, state.epoch))
      state.mark_fw_done(1'b0);
      return;
    end

    if (seen_this_epoch) begin
      if (((status == SOC_COMP_PASS) == last_pass) &&
          test_id == last_test_id[7:0])
        `uvm_error("STATUS_MON_DUP", $sformatf(
          "Duplicate completion in epoch=%0d test_id=%0d status=0x%02h",
          epoch, test_id, status))
      else
        `uvm_error("STATUS_MON_CONFLICT", $sformatf(
          "Conflicting completion in epoch=%0d test_id=%0d status=0x%02h (previous pass=%0b)",
          epoch, test_id, status, last_pass))
      return;
    end

    seen_this_epoch = 1'b1;
    last_test_id = test_id;
    last_pass = (status == SOC_COMP_PASS);
    total_completions++;
    state.mark_fw_completion(test_id, epoch, last_pass);
    `uvm_info("STATUS_MON", $sformatf(
      "Completion accepted: test_id=%0d epoch=%0d status=%s",
      test_id, epoch, last_pass ? "PASS" : "FAIL"), UVM_LOW)
  endfunction

  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (cfg == null) return;
    if (cfg.expect_fw_completion && !state.fw_done)
      `uvm_error("STATUS_MON", "Expected firmware completion record was not observed")
  endfunction
endclass
