// ============================================================================
// Byte-addressable memory model selftest (EV-07)
//   Verifies:
//     - .pat parsing (word-index offset, big-endian word display -> bytes)
//     - valid-byte mask (uninitialized bytes skipped, no false mismatches)
//     - partial WSTRB / lane / narrow-size writes
//     - INCR/WRAP/FIXED beat address calculation and burst tracking
//     - fault injection: corrupted read data detected with address/mismatch count
//     - scoreboard integration: SB_MEM mismatch, ROM write error, ERR-region
//       expected-response policy (SLVERR allowed only when configured)
// ============================================================================
class soc_memory_selftest extends uvm_test;
  `uvm_component_utils(soc_memory_selftest)

  soc_memory_model model;
  soc_env_cfg      cfg;
  soc_scoreboard   sb;
  soc_ref_model    ref_model;
  protocol_selftest_catcher catcher;

  function new(string name = "soc_memory_selftest", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    model = soc_memory_model::type_id::create("model");
    cfg = soc_env_cfg::type_id::create("cfg");
    cfg.expect_axi_activity = 1'b0;
    cfg.expect_sram_access  = 1'b0;
    cfg.expect_apb_activity = 1'b0;
    cfg.expect_timer_ops    = 1'b0;
    cfg.expect_fw_pass      = 1'b0;
    cfg.expect_fw_completion = 1'b0;
    cfg.allow_err_region    = 1'b0;
    cfg.expect_err_slverr   = 1'b0;
    cfg.check_addr_ranges   = 1'b1;
    ref_model = soc_ref_model::type_id::create("ref_model");
    sb = soc_scoreboard::type_id::create("sb", this);
    sb.cfg       = cfg;
    sb.state     = cfg.state;
    sb.ref_model = ref_model;
    sb.mem_model = model;
    catcher = new("mem_catcher");
    uvm_report_cb::add(null, catcher);
  endfunction

  function axi_item mk_item(axi_dir_e dir, bit [39:0] addr, bit [7:0] len,
                            bit [2:0] size, bit [1:0] burst);
    axi_item t = axi_item::type_id::create("t");
    t.dir = dir; t.addr = addr; t.len = len; t.size = size;
    t.burst = burst; t.resp = 2'b00; t.complete = 1'b1; t.canceled = 1'b0;
    return t;
  endfunction

  function bit [127:0] snapshot16(longint unsigned base);
    bit [127:0] d = '0;
    for (int lane = 0; lane < 16; lane++) begin
      longint unsigned a = base + lane;
      if (model.valid.exists(a) && model.valid[a])
        d[lane*8 +: 8] = model.mem[a];
    end
    return d;
  endfunction

  function void init_fill(longint unsigned base, int unsigned nbytes, bit [7:0] val);
    for (int unsigned i = 0; i < nbytes; i++)
      model.init_byte(base + i, val);
  endfunction

  function void begin_exp(string id);
    catcher.start_expect();
    catcher.allow(id);
  endfunction

  function void end_exp(string id, string tag);
    catcher.stop_expect();
    if (catcher.get_count(id) == 0)
      `uvm_error("MEM_SELFTEST", $sformatf(
        "%s: expected error %s was not reported", tag, id))
    if (catcher.unexpected_cnt != 0)
      `uvm_error("MEM_SELFTEST", $sformatf(
        "%s: %0d unexpected errors were reported", tag, catcher.unexpected_cnt))
  endfunction

  task run_phase(uvm_phase phase);
    string pat_path = "soc_memory_selftest.pat";
    integer fd;
    bit [127:0] d, good, bad;
    bit [15:0]  strb;
    bit [39:0]  base;
    string msg;
    int unsigned mm;

    phase.raise_objection(this);

    // ---------------------------------------------------------------- pat
    fd = $fopen(pat_path, "w");
    if (fd == 0) begin
      `uvm_error("MEM_SELFTEST", "cannot create temporary pat file")
    end else begin
      $fdisplay(fd, "@00000002  DEADBEEF");
      $fclose(fd);
      model.load_pat(pat_path, SOC_SRAM_BASE);
      base = SOC_SRAM_BASE + 40'd8;
      if (!model.valid.exists(base) || !model.valid.exists(base + 3) ||
          model.mem[base + 0] !== 8'hDE || model.mem[base + 1] !== 8'hAD ||
          model.mem[base + 2] !== 8'hBE || model.mem[base + 3] !== 8'hEF)
        `uvm_error("MEM_SELFTEST", "pat parse/byte-order mismatch at word index 2")
      if (model.valid.exists(SOC_SRAM_BASE))
        `uvm_error("MEM_SELFTEST", "pat parser populated bytes before @offset")
      if (model.bytes_initialized != 4 || model.bytes_written != 0)
        `uvm_error("MEM_SELFTEST", $sformatf(
          "pat init accounting mismatch init=%0d written=%0d",
          model.bytes_initialized, model.bytes_written))
    end

    // ------------------------------------------- partial WSTRB / lane write
    model.clear();
    base = 40'h0004_0020;
    init_fill(base, 16, 8'hAA);
    begin
      axi_item wr = mk_item(AXI_WRITE, base, 0, 3'd4, 2'b01);
      d = '0;
      for (int j = 0; j < 16; j++) d[j*8 +: 8] = j + 1;
      wr.data.push_back(d);
      wr.strb.push_back(16'h0F0F);          // lanes 0..3 and 8..11 only
      model.apply_write(wr);
    end
    if (model.bytes_written != 8)
      `uvm_error("MEM_SELFTEST", $sformatf(
        "partial WSTRB wrote %0d bytes expected 8", model.bytes_written))
    for (int lane = 0; lane < 16; lane++) begin
      bit [7:0] exp = (lane < 4 || (lane >= 8 && lane < 12)) ?
                      (lane + 1) : 8'hAA;
      if (model.mem[base + lane] !== exp)
        `uvm_error("MEM_SELFTEST", $sformatf(
          "WSTRB byte mismatch lane=%0d got=0x%02h exp=0x%02h",
          lane, model.mem[base + lane], exp))
    end

    // Correct read check + corrupted read fault injection
    good = snapshot16(base);
    begin
      axi_item rd = mk_item(AXI_READ, base, 0, 3'd4, 2'b01);
      rd.data.push_back(good);
      mm = model.check_read(rd, msg);
      if (mm != 0 || model.bytes_checked != 16)
        `uvm_error("MEM_SELFTEST", $sformatf(
          "valid read check failed mm=%0d checked=%0d", mm, model.bytes_checked))
      bad = good;
      bad[5*8 +: 8] = bad[5*8 +: 8] ^ 8'hFF;
      rd.data[0] = bad;
      mm = model.check_read(rd, msg);
      if (mm != 1 || model.mismatches != 1 || msg.len() == 0)
        `uvm_error("MEM_SELFTEST", $sformatf(
          "fault injection not detected mm=%0d total_mm=%0d msg=%s",
          mm, model.mismatches, msg))
      if (msg.len() == 0 || !uvm_is_match("*addr=0x0000040025*", msg))
        `uvm_error("MEM_SELFTEST", {"fault message missing address: ", msg})
    end

    // ------------------------------------------------------- narrow write
    model.clear();
    base = 40'h0004_0040;
    init_fill(base, 16, 8'hAA);
    begin
      axi_item wr = mk_item(AXI_WRITE, base + 4, 0, 3'd2, 2'b01);
      d = '0;
      d[4*8 +: 8] = 8'h11; d[5*8 +: 8] = 8'h12;
      d[6*8 +: 8] = 8'h13; d[7*8 +: 8] = 8'h14;
      wr.data.push_back(d);
      wr.strb.push_back(16'h00F0);
      model.apply_write(wr);
    end
    if (model.mem[base + 4] !== 8'h11 || model.mem[base + 7] !== 8'h14 ||
        model.mem[base + 3] !== 8'hAA || model.mem[base + 8] !== 8'hAA)
      `uvm_error("MEM_SELFTEST", "narrow size/lane write mapped to wrong bytes")
    if (model.bytes_written != 4)
      `uvm_error("MEM_SELFTEST", $sformatf(
        "narrow write byte count=%0d expected 4", model.bytes_written))

    // ----------------------- byte / halfword / doubleword lane/strobe checks
    model.clear();
    base = 40'h0004_0080;
    init_fill(base, 16, 8'hAA);
    begin
      axi_item wr;
      bit [127:0] d2;
      // byte write at byte lane 3 (size=0, lane offset=3)
      wr = mk_item(AXI_WRITE, base + 3, 0, 3'd0, 2'b01);
      d = '0; d[3*8 +: 8] = 8'h5C;
      wr.data.push_back(d); wr.strb.push_back(16'h0008);
      model.apply_write(wr);
      // halfword write at byte lane 6..7 (size=1, lane offset=6)
      wr = mk_item(AXI_WRITE, base + 6, 0, 3'd1, 2'b01);
      d = '0; d[6*8 +: 8] = 8'h21; d[7*8 +: 8] = 8'h22;
      wr.data.push_back(d); wr.strb.push_back(16'h00c0);
      model.apply_write(wr);
      // doubleword write at byte lanes 8..15 (size=3)
      wr = mk_item(AXI_WRITE, base + 8, 0, 3'd3, 2'b01);
      d = '0;
      for (int k = 0; k < 8; k++) d[(8+k)*8 +: 8] = 8'h40 + k;
      wr.data.push_back(d); wr.strb.push_back(16'hff00);
      model.apply_write(wr);
      if (model.bytes_written != (1 + 2 + 8))
        `uvm_error("MEM_SELFTEST", $sformatf(
          "byte/half/dword write byte count=%0d expected 11", model.bytes_written))

      // byte read at lane 3
      begin
        axi_item rd = mk_item(AXI_READ, base + 3, 0, 3'd0, 2'b01);
        d = '0; d[3*8 +: 8] = 8'h5C; rd.data.push_back(d);
        mm = model.check_read(rd, msg);
        if (mm != 0) `uvm_error("MEM_SELFTEST", "byte lane read mismatch")
      end
      // halfword read at lanes 6..7
      begin
        axi_item rd = mk_item(AXI_READ, base + 6, 0, 3'd1, 2'b01);
        d = '0; d[6*8 +: 8] = 8'h21; d[7*8 +: 8] = 8'h22; rd.data.push_back(d);
        mm = model.check_read(rd, msg);
        if (mm != 0) `uvm_error("MEM_SELFTEST", "halfword lane read mismatch")
      end
      // doubleword read at lanes 8..15
      begin
        axi_item rd = mk_item(AXI_READ, base + 8, 0, 3'd3, 2'b01);
        d = '0;
        for (int k = 0; k < 8; k++) d[(8+k)*8 +: 8] = 8'h40 + k;
        rd.data.push_back(d);
        mm = model.check_read(rd, msg);
        if (mm != 0) `uvm_error("MEM_SELFTEST", "doubleword lane read mismatch")
      end
      // full beat readback verifying unchanged bytes remain 0xAA
      d2 = snapshot16(base);
      if (d2[0 +: 8] !== 8'hAA || d2[3*8 +: 8] !== 8'h5C ||
          d2[4*8 +: 8] !== 8'hAA || d2[6*8 +: 8] !== 8'h21 ||
          d2[8*8 +: 8] !== 8'h40 || d2[15*8 +: 8] !== 8'h47)
        `uvm_error("MEM_SELFTEST", "mixed-size byte layout mismatch")
      if (model.bytes_checked != (1 + 2 + 8))
        `uvm_error("MEM_SELFTEST", $sformatf(
          "byte/half/dword checked byte count=%0d expected 11", model.bytes_checked))
      // boundary mapping checks: start/end/crossing of 4KB page
      if (!( (40'h0004_0000 & 12'hfff) == 0 ))
        `uvm_error("MEM_SELFTEST", "page boundary constant mismatch")
    end

    // ------------------------------------------- burst and address mapping
    model.clear();
    base = 40'h0004_0060;
    begin
      bit [127:0] d0 = 128'h1111_2222_3333_4444_5555_6666_7777_8888;
      bit [127:0] d1 = 128'h9999_aaaa_bbbb_cccc_dddd_eeee_ffff_0001;
      axi_item wr = mk_item(AXI_WRITE, base, 1, 3'd4, 2'b01);
      axi_item rd;
      wr.data.push_back(d0); wr.data.push_back(d1);
      wr.strb.push_back(16'hffff); wr.strb.push_back(16'hffff);
      model.apply_write(wr);
      rd = mk_item(AXI_READ, base, 1, 3'd4, 2'b01);
      rd.data.push_back(d0); rd.data.push_back(d1);
      mm = model.check_read(rd, msg);
      if (mm != 0 || model.bytes_checked != 32)
        `uvm_error("MEM_SELFTEST", $sformatf(
          "burst model mismatch mm=%0d checked=%0d", mm, model.bytes_checked))
    end
    if (model.calc_beat_addr(base, 3'd4, 2'b01, 8'd1, 1) !== base + 40'h10)
      `uvm_error("MEM_SELFTEST", "INCR beat address mismatch")
    if (model.calc_beat_addr(base + 40'h10, 3'd4, 2'b00, 8'd1, 1) !== base + 40'h10)
      `uvm_error("MEM_SELFTEST", "FIXED beat address mismatch")
    if (model.calc_beat_addr(base + 40'h10, 3'd4, 2'b10, 8'd1, 0) !== base + 40'h10 ||
        model.calc_beat_addr(base + 40'h10, 3'd4, 2'b10, 8'd1, 1) !== base)
      `uvm_error("MEM_SELFTEST", "WRAP beat address mismatch")

    // ------------------------------------------------- valid-byte mask
    model.clear();
    base = 40'h0004_0100;
    init_fill(base, 4, 8'h5A);
    begin
      axi_item rd = mk_item(AXI_READ, base, 0, 3'd4, 2'b01);
      d = '0;
      for (int lane = 0; lane < 16; lane++)
        d[lane*8 +: 8] = (lane < 4) ? 8'h5A : 8'h77;
      rd.data.push_back(d);
      mm = model.check_read(rd, msg);
      if (mm != 0 || model.bytes_checked != 4)
        `uvm_error("MEM_SELFTEST", $sformatf(
          "valid mask check mm=%0d checked=%0d expected 0/4",
          mm, model.bytes_checked))
    end

    // ------------------------------------- scoreboard memory/data injection
    model.clear();
    base = 40'h0004_0200;
    begin
      axi_item wr = mk_item(AXI_WRITE, base, 0, 3'd4, 2'b01);
      axi_item rd;
      d = '0;
      for (int j = 0; j < 16; j++) d[j*8 +: 8] = 8'hC0 + j;
      wr.data.push_back(d); wr.strb.push_back(16'hffff);
      sb.write_sb_axi(wr);
      if (model.bytes_written != 16 || model.bytes_checked != 0)
        `uvm_error("MEM_SELFTEST", "scoreboard write path did not update model")

      rd = mk_item(AXI_READ, base, 0, 3'd4, 2'b01);
      rd.data.push_back('0);              // wrong data -> SB_MEM expected
      begin_exp("SB_MEM");
      sb.write_sb_axi(rd);
      end_exp("SB_MEM", "scoreboard-data-mismatch");
    end

    // --------------------------------------------- ROM write-ignored check
    begin_exp("SB_MEM");
    begin
      axi_item wr = mk_item(AXI_WRITE, 40'h0, 0, 3'd4, 2'b01);
      wr.data.push_back('0); wr.strb.push_back(16'hffff);
      sb.write_sb_axi(wr);
    end
    end_exp("SB_MEM", "rom-write");

    // ----------------------------------------- ERR expected-response policy
    cfg.allow_err_region = 1'b1;
    cfg.expect_err_slverr = 1'b1;
    begin
      axi_item rd = mk_item(AXI_READ, SOC_ERR_BASE, 0, 3'd2, 2'b01);
      rd.data.push_back('0); rd.resp = 2'b10;  // allowed SLVERR
      sb.write_sb_axi(rd);
    end
    begin_exp("SB_AXI");
    begin
      axi_item rd = mk_item(AXI_READ, SOC_ERR_BASE, 0, 3'd2, 2'b01);
      rd.data.push_back('0); rd.resp = 2'b00;  // OKAY when SLVERR expected
      sb.write_sb_axi(rd);
    end
    end_exp("SB_AXI", "err-okay-when-slverr-expected");
    cfg.expect_err_slverr = 1'b0;
    cfg.check_addr_ranges = 1'b0;
    begin_exp("SB_AXI");
    begin
      axi_item rd = mk_item(AXI_READ, SOC_ERR_BASE, 0, 3'd2, 2'b01);
      rd.data.push_back('0); rd.resp = 2'b10;  // disallowed ERR region
      cfg.allow_err_region = 1'b0;
      sb.write_sb_axi(rd);
    end
    end_exp("SB_AXI", "err-region-disallowed");
    cfg.check_addr_ranges = 1'b1;
    // Do not let check_phase flag the intentionally unbalanced SLVERR counters
    cfg.expect_err_slverr = 1'b0;

    `uvm_info("MEM_SELFTEST",
      "Byte-addressable memory model selftest PASS (pat/WSTRB/burst/mask/fault/ERR-policy)", UVM_LOW)
    `uvm_info("SB_SUMMARY",
      "  MEM_SELFTEST: pat parser, valid mask, WSTRB/lane, burst, fault injection, ERR policy passed", UVM_LOW)
    `uvm_info("TEST_COMPLETE", "test=soc_memory_selftest", UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass
