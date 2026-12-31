// ============================================================================
// AXI master (CPU BIU) monitor - passive
//   - AR/R and AW/W/B matching by ID (per-ID queues, same-ID in-order,
//     cross-ID out-of-order allowed)
//   - AW/W independently captured (W-before-AW buffering supported)
//   - per-beat data/strb/resp/last + synthetic WID preserved
//   - checks X/Z payloads, unknown/unsolicited IDs, LAST/beat count,
//     pending transactions at check_phase
// ============================================================================
class axi_monitor extends uvm_monitor;
  `uvm_component_utils(axi_monitor)

  typedef struct packed {
    bit [127:0] data;
    bit [15:0]  strb;
    bit         last;
    bit [7:0]   wid;
    int unsigned stall;
  } w_beat_t;

  axi_agent_cfg cfg;
  virtual axi_if vif;
  uvm_analysis_port #(axi_item) ap;

  // Read transactions awaiting R beats (matched by RID)
  axi_item rd_pending_q[$];
  bit      rd_rlen_err_q[$];

  // Write transactions:
  //   aw_need_w_q : AW accepted, W burst not finished
  //   b_pending_q : W burst finished, awaiting B response
  //   w_early_q   : W beats arrived before their AW
  axi_item aw_need_w_q[$];
  bit      aw_wlen_err_q[$];
  axi_item b_pending_q[$];
  w_beat_t w_early_q[$];

  // Coverage/observation metadata (EV-11)
  longint unsigned cycle_cnt;
  int unsigned ar_stall_cnt;
  int unsigned aw_stall_cnt;
  int unsigned w_stall_cnt;
  int unsigned r_stall_cnt;
  int unsigned b_stall_cnt;
  int unsigned next_accept_order;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(axi_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("AXI_MON", "axi_agent_cfg 'cfg' not found in config_db")
    if (cfg == null || cfg.vif == null)
      `uvm_fatal("AXI_MON", "axi_agent_cfg.vif is null")
    vif = cfg.vif;
  endfunction

  function int unsigned cur_epoch();
    return (cfg.state != null) ? cfg.state.epoch : 0;
  endfunction

  function void cancel_all_at_reset();
    foreach (rd_pending_q[i]) begin
      rd_pending_q[i].canceled = 1'b1;
      rd_pending_q[i].complete = 1'b0;
      rd_pending_q[i].end_time = $time;
    end
    foreach (aw_need_w_q[i]) begin
      aw_need_w_q[i].canceled = 1'b1;
      aw_need_w_q[i].complete = 1'b0;
      aw_need_w_q[i].end_time = $time;
    end
    foreach (b_pending_q[i]) begin
      b_pending_q[i].canceled = 1'b1;
      b_pending_q[i].complete = 1'b0;
      b_pending_q[i].end_time = $time;
    end
    rd_pending_q.delete();
    rd_rlen_err_q.delete();
    aw_need_w_q.delete();
    aw_wlen_err_q.delete();
    b_pending_q.delete();
    w_early_q.delete();
    ar_stall_cnt = 0;
    aw_stall_cnt = 0;
    w_stall_cnt = 0;
    r_stall_cnt = 0;
    b_stall_cnt = 0;
    if (cfg.state != null) cfg.state.pending_axi_txns = 0;
  endfunction

  function void append_w_beat(axi_item tr, w_beat_t b);
    if (tr.data.size() == 0 && !tr.w_before_aw) begin
      tr.aw_w_gap_cycles = (cycle_cnt >= tr.aw_accept_cycle) ?
                           (cycle_cnt - tr.aw_accept_cycle) : 0;
    end
    tr.data.push_back(b.data);
    tr.strb.push_back(b.strb);
    tr.last_q.push_back(b.last);
    tr.wid_q.push_back(b.wid);
    tr.stall_cycles += b.stall;
    if (b.wid != tr.id)
      `uvm_error("AXI_MON_WID", $sformatf(
        "WID mismatch: WID=0x%02h AWID=0x%02h addr=0x%010h",
        b.wid, tr.id, tr.addr))
  endfunction

  function void handle_w_beat(w_beat_t b);
    if (aw_need_w_q.size() == 0) begin
      // AXI allows W before AW; hold until AW arrives.
      w_early_q.push_back(b);
    end else begin
      axi_item tr = aw_need_w_q[0];
      append_w_beat(tr, b);
      if (b.last) begin
        if (tr.data.size() != tr.beat_count() && !aw_wlen_err_q[0]) begin
          `uvm_error("AXI_MON_WLEN", $sformatf(
            "Write beats=%0d != len+1=%0d addr=0x%010h",
            tr.data.size(), tr.beat_count(), tr.addr))
          aw_wlen_err_q[0] = 1'b1;
        end
        void'(aw_need_w_q.pop_front());
        void'(aw_wlen_err_q.pop_front());
        b_pending_q.push_back(tr);
      end else if (tr.data.size() == tr.beat_count()) begin
        if (!aw_wlen_err_q[0]) begin
          `uvm_error("AXI_MON_WLEN", $sformatf(
            "WLAST missing on expected final beat addr=0x%010h len=%0d",
            tr.addr, tr.len))
          aw_wlen_err_q[0] = 1'b1;
        end
      end else if (tr.data.size() > tr.beat_count()) begin
        if (!aw_wlen_err_q[0]) begin
          `uvm_error("AXI_MON_WLEN", $sformatf(
            "Excess W beats addr=0x%010h len=%0d beats=%0d",
            tr.addr, tr.len, tr.data.size()))
          aw_wlen_err_q[0] = 1'b1;
        end
      end
    end
  endfunction

  task run_phase(uvm_phase phase);
    forever begin
      @(vif.mon_cb);
      if (!vif.rst_n) begin
        cancel_all_at_reset();
        continue;
      end

      // ---------------- AR channel ----------------
      if (vif.mon_cb.arvalid && !vif.mon_cb.arready)
        ar_stall_cnt++;
      if (vif.mon_cb.arvalid && vif.mon_cb.arready) begin
        if ($isunknown({vif.mon_cb.araddr, vif.mon_cb.arlen, vif.mon_cb.arsize,
                        vif.mon_cb.arburst, vif.mon_cb.arid, vif.mon_cb.arprot,
                        vif.mon_cb.arcache, vif.mon_cb.arlock})) begin
          `uvm_error("AXI_MON_XZ", "AR payload contains X/Z on handshake")
        end else begin
          axi_item tr = axi_item::type_id::create("rd_tr");
          tr.dir        = AXI_READ;
          tr.addr       = vif.mon_cb.araddr;
          tr.id         = vif.mon_cb.arid;
          tr.len        = vif.mon_cb.arlen;
          tr.size       = vif.mon_cb.arsize;
          tr.burst      = vif.mon_cb.arburst;
          tr.prot       = vif.mon_cb.arprot;
          tr.cache      = vif.mon_cb.arcache;
          tr.lock       = vif.mon_cb.arlock;
          tr.start_time = $time;
          tr.epoch      = cur_epoch();
          tr.outstanding_rd = rd_pending_q.size();
          tr.outstanding_wr = aw_need_w_q.size() + b_pending_q.size();
          tr.accept_order = next_accept_order++;
          tr.stall_cycles = ar_stall_cnt;
          rd_pending_q.push_back(tr);
          rd_rlen_err_q.push_back(1'b0);
          if (cfg.state != null) cfg.state.pending_axi_txns++;
          `uvm_info("AXI_MON", $sformatf("AR addr=0x%010h len=%0d size=%0d burst=%0d id=%0d",
                    tr.addr, tr.len, tr.size, tr.burst, tr.id), UVM_HIGH)
        end
        ar_stall_cnt = 0;
      end else if (!vif.mon_cb.arvalid) begin
        ar_stall_cnt = 0;
      end

      // ---------------- AW channel ----------------
      if (vif.mon_cb.awvalid && !vif.mon_cb.awready)
        aw_stall_cnt++;
      if (vif.mon_cb.awvalid && vif.mon_cb.awready) begin
        if ($isunknown({vif.mon_cb.awaddr, vif.mon_cb.awlen, vif.mon_cb.awsize,
                        vif.mon_cb.awburst, vif.mon_cb.awid, vif.mon_cb.awprot,
                        vif.mon_cb.awcache, vif.mon_cb.awlock})) begin
          `uvm_error("AXI_MON_XZ", "AW payload contains X/Z on handshake")
        end else begin
          axi_item tr = axi_item::type_id::create("wr_tr");
          bit done = 1'b0;
          bit len_err = 1'b0;
          tr.dir        = AXI_WRITE;
          tr.addr       = vif.mon_cb.awaddr;
          tr.id         = vif.mon_cb.awid;
          tr.len        = vif.mon_cb.awlen;
          tr.size       = vif.mon_cb.awsize;
          tr.burst      = vif.mon_cb.awburst;
          tr.prot       = vif.mon_cb.awprot;
          tr.cache      = vif.mon_cb.awcache;
          tr.lock       = vif.mon_cb.awlock;
          tr.start_time = $time;
          tr.epoch      = cur_epoch();
          tr.outstanding_rd = rd_pending_q.size();
          tr.outstanding_wr = aw_need_w_q.size() + b_pending_q.size();
          tr.accept_order = next_accept_order++;
          tr.stall_cycles = aw_stall_cnt;
          tr.aw_accept_cycle = cycle_cnt;
          if (cfg.state != null) cfg.state.pending_axi_txns++;

          // Pair any W beats that arrived before this AW.
          if (w_early_q.size() > 0) begin
            tr.w_before_aw = 1'b1;
            tr.aw_w_gap_cycles = 0;
          end
          while (w_early_q.size() > 0 && !done) begin
            w_beat_t b = w_early_q.pop_front();
            append_w_beat(tr, b);
            if (b.last) begin
              if (tr.data.size() != tr.beat_count() && !len_err) begin
                `uvm_error("AXI_MON_WLEN", $sformatf(
                  "Write beats=%0d != len+1=%0d addr=0x%010h",
                  tr.data.size(), tr.beat_count(), tr.addr))
                len_err = 1'b1;
              end
              done = 1'b1;
            end else if (tr.data.size() >= tr.beat_count()) begin
              if (!len_err) begin
                `uvm_error("AXI_MON_WLEN", $sformatf(
                  "WLAST missing on expected final beat addr=0x%010h len=%0d",
                  tr.addr, tr.len))
                len_err = 1'b1;
              end
            end
          end
          if (done)
            b_pending_q.push_back(tr);
          else begin
            aw_need_w_q.push_back(tr);
            aw_wlen_err_q.push_back(len_err);
          end
          `uvm_info("AXI_MON", $sformatf("AW addr=0x%010h len=%0d size=%0d burst=%0d id=%0d",
                    tr.addr, tr.len, tr.size, tr.burst, tr.id), UVM_HIGH)
        end
        aw_stall_cnt = 0;
      end else if (!vif.mon_cb.awvalid) begin
        aw_stall_cnt = 0;
      end

      // ---------------- W channel ----------------
      if (vif.mon_cb.wvalid && !vif.mon_cb.wready)
        w_stall_cnt++;
      if (vif.mon_cb.wvalid && vif.mon_cb.wready) begin
        if ($isunknown({vif.mon_cb.wdata, vif.mon_cb.wstrb,
                        vif.mon_cb.wlast, vif.mon_cb.wid})) begin
          `uvm_error("AXI_MON_XZ", $sformatf(
            "W payload contains X/Z on handshake wdata=0x%032h wstrb=0x%04h wlast=%0b wid=0x%02h",
            vif.mon_cb.wdata, vif.mon_cb.wstrb, vif.mon_cb.wlast, vif.mon_cb.wid))
        end else begin
          w_beat_t b;
          b.data = vif.mon_cb.wdata;
          b.strb = vif.mon_cb.wstrb;
          b.last = vif.mon_cb.wlast;
          b.wid  = vif.mon_cb.wid;
          b.stall = w_stall_cnt;
          handle_w_beat(b);
        end
        w_stall_cnt = 0;
      end else if (!vif.mon_cb.wvalid) begin
        w_stall_cnt = 0;
      end

      // ---------------- B channel ----------------
      if (vif.mon_cb.bvalid && !vif.mon_cb.bready)
        b_stall_cnt++;
      if (vif.mon_cb.bvalid && vif.mon_cb.bready) begin
        if ($isunknown({vif.mon_cb.bid, vif.mon_cb.bresp})) begin
          `uvm_error("AXI_MON_XZ", "B payload contains X/Z on handshake")
        end else begin
          int idx = -1;
          foreach (b_pending_q[i]) begin
            if (b_pending_q[i].id == vif.mon_cb.bid) begin
              idx = i;
              break;
            end
          end
          if (idx < 0) begin
            `uvm_error("AXI_MON_BID", $sformatf(
              "B response with unknown/unsolicited BID=0x%02h bresp=%0d",
              vif.mon_cb.bid, vif.mon_cb.bresp))
          end else begin
            axi_item tr = b_pending_q[idx];
            foreach (b_pending_q[j]) begin
              if (j != idx && b_pending_q[j].accept_order < tr.accept_order &&
                  b_pending_q[j].id != tr.id)
                tr.cross_id_order = 1'b1;
            end
            b_pending_q.delete(idx);
            tr.resp = vif.mon_cb.bresp;
            tr.resp_q.push_back(vif.mon_cb.bresp);
            tr.stall_cycles += b_stall_cnt;
            tr.end_time = $time;
            tr.complete = 1'b1;
            if (cfg.state != null && cfg.state.pending_axi_txns > 0)
              cfg.state.pending_axi_txns--;
            ap.write(tr);
            `uvm_info("AXI_MON", {"DONE ", tr.convert2string()}, UVM_HIGH)
          end
        end
        b_stall_cnt = 0;
      end else if (!vif.mon_cb.bvalid) begin
        b_stall_cnt = 0;
      end

      // ---------------- R channel ----------------
      if (vif.mon_cb.rvalid && !vif.mon_cb.rready)
        r_stall_cnt++;
      if (vif.mon_cb.rvalid && vif.mon_cb.rready) begin
        if ($isunknown({vif.mon_cb.rid, vif.mon_cb.rdata,
                        vif.mon_cb.rresp, vif.mon_cb.rlast})) begin
          `uvm_error("AXI_MON_XZ", "R payload contains X/Z on handshake")
        end else begin
          int idx = -1;
          foreach (rd_pending_q[i]) begin
            if (rd_pending_q[i].id == vif.mon_cb.rid) begin
              idx = i;
              break;
            end
          end
          if (idx < 0) begin
            `uvm_error("AXI_MON_RID", $sformatf(
              "R beat with unknown/unsolicited RID=0x%02h rresp=%0d",
              vif.mon_cb.rid, vif.mon_cb.rresp))
          end else begin
            axi_item tr = rd_pending_q[idx];
            tr.data.push_back(vif.mon_cb.rdata);
            tr.resp_q.push_back(vif.mon_cb.rresp);
            tr.last_q.push_back(vif.mon_cb.rlast);
            if (vif.mon_cb.rresp != 2'b00 && tr.resp == 2'b00)
              tr.resp = vif.mon_cb.rresp;
            if (vif.mon_cb.rlast) begin
              if (tr.data.size() != tr.beat_count() && !rd_rlen_err_q[idx]) begin
                `uvm_error("AXI_MON_RLEN", $sformatf(
                  "Read beats=%0d != len+1=%0d addr=0x%010h",
                  tr.data.size(), tr.beat_count(), tr.addr))
              end
              for (int j = 0; j < rd_pending_q.size(); j++) begin
                if (j != idx && rd_pending_q[j].accept_order < tr.accept_order &&
                    rd_pending_q[j].id != tr.id)
                  tr.cross_id_order = 1'b1;
              end
              tr.stall_cycles += r_stall_cnt;
              rd_pending_q.delete(idx);
              rd_rlen_err_q.delete(idx);
              tr.end_time = $time;
              tr.complete = 1'b1;
              if (cfg.state != null && cfg.state.pending_axi_txns > 0)
                cfg.state.pending_axi_txns--;
              ap.write(tr);
              `uvm_info("AXI_MON", {"DONE ", tr.convert2string()}, UVM_HIGH)
            end else if (tr.data.size() == tr.beat_count()) begin
              if (!rd_rlen_err_q[idx]) begin
                `uvm_error("AXI_MON_RLEN", $sformatf(
                  "RLAST missing on expected final beat addr=0x%010h len=%0d",
                  tr.addr, tr.len))
                rd_rlen_err_q[idx] = 1'b1;
              end
            end else if (tr.data.size() > tr.beat_count()) begin
              if (!rd_rlen_err_q[idx]) begin
                `uvm_error("AXI_MON_RLEN", $sformatf(
                  "Excess R beats addr=0x%010h len=%0d beats=%0d",
                  tr.addr, tr.len, tr.data.size()))
                rd_rlen_err_q[idx] = 1'b1;
              end
            end
          end
        end
      end
    end
  endtask

  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (rd_pending_q.size() != 0 || aw_need_w_q.size() != 0 ||
        b_pending_q.size() != 0 || w_early_q.size() != 0)
      `uvm_error("AXI_MON_PENDING", $sformatf(
        "Pending AXI transactions at check_phase: rd=%0d aw_wait_w=%0d b_wait=%0d early_w=%0d",
        rd_pending_q.size(), aw_need_w_q.size(), b_pending_q.size(),
        w_early_q.size()))
  endfunction
endclass
