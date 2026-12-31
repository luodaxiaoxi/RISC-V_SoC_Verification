// ============================================================================
// Bridge checker (EV-09): correlates upstream AXI transactions targeting the
// timer/APB window with downstream APB timer-slot transactions.
// Checks direction, address, response, APB word data vs AXI lane/WSTRB data,
// data width/lane placement, epoch and transaction count pairing.
// Used by the SoC environment (main AXI<->APB path) and bridge bench.
// ============================================================================
`uvm_analysis_imp_decl(_brg_axi)
`uvm_analysis_imp_decl(_brg_apb)
`uvm_analysis_imp_decl(_brg_reset)

class soc_bridge_checker extends uvm_component;
  `uvm_component_utils(soc_bridge_checker)

  uvm_analysis_imp_brg_axi   #(axi_item,   soc_bridge_checker) axi_imp;
  uvm_analysis_imp_brg_apb   #(apb_item,   soc_bridge_checker) apb_imp;
  uvm_analysis_imp_brg_reset #(reset_item, soc_bridge_checker) reset_imp;

  bit enable = 1'b1;

  axi_item axi_wr_q[$];
  axi_item axi_rd_q[$];
  apb_item apb_wr_q[$];
  apb_item apb_rd_q[$];

  int unsigned axi_seen;
  int unsigned apb_seen;
  int unsigned matched_count;
  int unsigned mismatches;
  int unsigned reset_skipped;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    axi_imp   = new("axi_imp", this);
    apb_imp   = new("apb_imp", this);
    reset_imp = new("reset_imp", this);
  endfunction

  function void reset_state();
    axi_wr_q.delete();
    axi_rd_q.delete();
    apb_wr_q.delete();
    apb_rd_q.delete();
    axi_seen = 0;
    apb_seen = 0;
    matched_count = 0;
    mismatches = 0;
    reset_skipped = 0;
  endfunction

  function int unsigned pending_count();
    return axi_wr_q.size() + axi_rd_q.size() +
           apb_wr_q.size() + apb_rd_q.size();
  endfunction

  function void write_brg_reset(reset_item tr);
    if (tr != null && tr.kind == RESET_ASSERT) begin
      reset_skipped += pending_count();
      if (pending_count() != 0)
        `uvm_info("BRG_CHK", $sformatf(
          "Reset ASSERT epoch=%0d: discarding %0d in-flight bridge samples",
          tr.epoch, pending_count()), UVM_MEDIUM)
      axi_wr_q.delete(); axi_rd_q.delete();
      apb_wr_q.delete(); apb_rd_q.delete();
    end
  endfunction

  function void write_brg_axi(axi_item tr);
    if (!enable || tr == null) return;
    if (!tr.complete || tr.canceled) return;
    // Only the timer/APB target window is observable on the downstream side
    if (tr.addr < SOC_TIMER_BASE || tr.addr > SOC_TIMER_END) return;
    axi_seen++;
    if (tr.dir == AXI_WRITE) axi_wr_q.push_back(tr);
    else                     axi_rd_q.push_back(tr);
    try_match();
  endfunction

  function void write_brg_apb(apb_item tr);
    if (!enable || tr == null) return;
    if (!tr.complete || tr.canceled) return;
    apb_seen++;
    if (tr.write) apb_wr_q.push_back(tr);
    else          apb_rd_q.push_back(tr);
    try_match();
  endfunction

  function void try_match();
    while (axi_wr_q.size() > 0 && apb_wr_q.size() > 0) begin
      axi_item a = axi_wr_q.pop_front();
      apb_item p = apb_wr_q.pop_front();
      check_pair(a, p, 1'b1);
    end
    while (axi_rd_q.size() > 0 && apb_rd_q.size() > 0) begin
      axi_item a = axi_rd_q.pop_front();
      apb_item p = apb_rd_q.pop_front();
      check_pair(a, p, 1'b0);
    end
  endfunction

  function void check_pair(axi_item a, apb_item p, bit is_write);
    bit [31:0] exp_word;
    bit [31:0] got_word;
    bit [3:0]  byte_mask;
    bit [15:0] exp_lane_mask;
    bit [15:0] strb;
    int unsigned nbytes;
    int unsigned lane_base;
    bit data_bad;
    bit lane_bad;

    matched_count++;

    // Direction
    if (is_write != p.write) begin
      mismatches++;
      `uvm_error("BRG_DIR", $sformatf(
        "AXI dir=%s but APB write=%0b addr=0x%010h",
        is_write ? "WRITE" : "READ", p.write, a.addr))
      return;
    end

    // Address (word address compare, low 2 bits ignored)
    if (a.addr[39:2] !== p.addr[39:2]) begin
      mismatches++;
      `uvm_error("BRG_ADDR", $sformatf(
        "AXI addr=0x%010h != APB addr=0x%010h", a.addr, p.addr))
    end

    // Epoch metadata (if both sides carry it)
    if (a.epoch != p.epoch) begin
      mismatches++;
      `uvm_error("BRG_EPOCH", $sformatf(
        "AXI epoch=%0d != APB epoch=%0d addr=0x%010h",
        a.epoch, p.epoch, a.addr))
    end

    // Response correlation (bridge/timer path expected OKAY)
    if (a.resp !== 2'b00) begin
      mismatches++;
      `uvm_error("BRG_RESP", $sformatf(
        "AXI response=%0d expected OKAY addr=0x%010h dir=%s",
        a.resp, a.addr, is_write ? "WRITE" : "READ"))
    end

    nbytes    = 1 << a.size;
    lane_base = a.addr[3:0];          // byte lane offset within 128-bit beat
    if (a.size > 3'd2 || nbytes != 4) begin
      mismatches++;
      `uvm_error("BRG_LANE", $sformatf(
        "Unsupported AXI size=%0d (%0d bytes) for 32-bit APB bridge addr=0x%010h",
        a.size, nbytes, a.addr))
      return;
    end

    if (is_write) begin
      if (a.data.size() == 0 || a.strb.size() == 0) begin
        mismatches++;
        `uvm_error("BRG_DATA", "AXI write missing WDATA/WSTRB beat")
        return;
      end
      strb = a.strb[0];
      exp_lane_mask = 16'h000f << lane_base;
      lane_bad = ((strb & ~exp_lane_mask) != 16'h0) ||
                 ((strb & exp_lane_mask) == 16'h0);
      if (lane_bad) begin
        mismatches++;
        `uvm_error("BRG_LANE", $sformatf(
          "AXI WSTRB=0x%04h does not match addr lane offset %0d (mask=0x%04h) addr=0x%010h",
          strb, lane_base, exp_lane_mask, a.addr))
        return;
      end
      exp_word  = 32'h0;
      byte_mask = 4'h0;
      for (int k = 0; k < 4; k++) begin
        int lane = lane_base + k;
        if (strb[lane]) begin
          byte_mask[k] = 1'b1;
          exp_word[k*8 +: 8] = a.data[0][lane*8 +: 8];
        end
      end
      data_bad = 1'b0;
      for (int k = 0; k < 4; k++) begin
        if (byte_mask[k] && (p.data[k*8 +: 8] !== exp_word[k*8 +: 8]))
          data_bad = 1'b1;
      end
      if (data_bad) begin
        mismatches++;
        `uvm_error("BRG_DATA", $sformatf(
          "AXI->APB write data mismatch addr=0x%010h mask=0x%0h APB=0x%08h AXI_lane=0x%08h",
          a.addr, byte_mask, p.data, exp_word))
      end
    end else begin
      if (a.data.size() == 0) begin
        mismatches++;
        `uvm_error("BRG_DATA", "AXI read missing RDATA beat")
        return;
      end
      data_bad = 1'b0;
      for (int k = 0; k < 4; k++) begin
        int lane = lane_base + k;
        if (lane >= 16 ||
            a.data[0][lane*8 +: 8] !== p.data[k*8 +: 8]) begin
          data_bad = 1'b1;
        end
      end
      if (data_bad) begin
        mismatches++;
        `uvm_error("BRG_DATA", $sformatf(
          "AXI<-APB read data mismatch addr=0x%010h APB=0x%08h AXI_data=0x%032h",
          a.addr, p.data, a.data[0]))
      end
    end
  endfunction

  function void check_pending(string tag = "BRG_CHK");
    // Unmatched opposite-direction leftovers indicate a direction fault
    // rather than a missing transaction.
    while (axi_wr_q.size() > 0 && apb_rd_q.size() > 0) begin
      axi_item a = axi_wr_q.pop_front();
      apb_item p = apb_rd_q.pop_front();
      mismatches++;
      `uvm_error("BRG_DIR", $sformatf(
        "%s: AXI WRITE addr=0x%010h paired with APB READ addr=0x%010h",
        tag, a.addr, p.addr))
    end
    while (axi_rd_q.size() > 0 && apb_wr_q.size() > 0) begin
      axi_item a = axi_rd_q.pop_front();
      apb_item p = apb_wr_q.pop_front();
      mismatches++;
      `uvm_error("BRG_DIR", $sformatf(
        "%s: AXI READ addr=0x%010h paired with APB WRITE addr=0x%010h",
        tag, a.addr, p.addr))
    end
    if (pending_count() != 0)
      `uvm_error("BRG_CNT", $sformatf(
        "%s: unmatched bridge transactions pending: axi_wr=%0d axi_rd=%0d apb_wr=%0d apb_rd=%0d",
        tag, axi_wr_q.size(), axi_rd_q.size(),
        apb_wr_q.size(), apb_rd_q.size()))
    if (axi_seen != apb_seen)
      `uvm_error("BRG_CNT", $sformatf(
        "%s: AXI seen=%0d != APB seen=%0d", tag, axi_seen, apb_seen))
  endfunction

  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (!enable) return;
    check_pending("check_phase");
    `uvm_info("BRG_SUMMARY", $sformatf(
      "matched=%0d axi_seen=%0d apb_seen=%0d mismatches=%0d reset_skipped=%0d pending=%0d",
      matched_count, axi_seen, apb_seen, mismatches, reset_skipped,
      pending_count()), UVM_LOW)
  endfunction
endclass
