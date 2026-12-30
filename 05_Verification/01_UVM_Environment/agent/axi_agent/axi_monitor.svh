// ============================================================================
// AXI master (CPU BIU) monitor - passive
// ============================================================================
class axi_monitor extends uvm_monitor;
  `uvm_component_utils(axi_monitor)

  virtual axi_if vif;
  uvm_analysis_port #(axi_item) ap;

  axi_item rd_q[$];
  axi_item wr_q[$];
  axi_item b_q[$];

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual axi_if)::get(this, "", "axi_vif", vif))
      `uvm_fatal("AXI_MON", "virtual interface axi_vif not found in config_db")
  endfunction

  task run_phase(uvm_phase phase);
    rd_q.delete();
    wr_q.delete();
    b_q.delete();
    forever begin
      @(vif.mon_cb);
      if (!vif.rst_n) begin
        rd_q.delete();
        wr_q.delete();
        b_q.delete();
        continue;
      end

      // ---------------- AR channel ----------------
      if (vif.mon_cb.arvalid && vif.mon_cb.arready) begin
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
        rd_q.push_back(tr);
        `uvm_info("AXI_MON", $sformatf("AR addr=0x%010h len=%0d size=%0d burst=%0d id=%0d",
                  tr.addr, tr.len, tr.size, tr.burst, tr.id), UVM_HIGH)
      end

      // ---------------- AW channel ----------------
      if (vif.mon_cb.awvalid && vif.mon_cb.awready) begin
        axi_item tr = axi_item::type_id::create("wr_tr");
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
        wr_q.push_back(tr);
        `uvm_info("AXI_MON", $sformatf("AW addr=0x%010h len=%0d size=%0d burst=%0d id=%0d",
                  tr.addr, tr.len, tr.size, tr.burst, tr.id), UVM_HIGH)
      end

      // ---------------- W channel ----------------
      if (vif.mon_cb.wvalid && vif.mon_cb.wready) begin
        if (wr_q.size() == 0) begin
          `uvm_error("AXI_MON", "W beat observed without pending AW transaction")
        end else begin
          axi_item tr = wr_q[0];
          tr.data.push_back(vif.mon_cb.wdata);
          tr.strb.push_back(vif.mon_cb.wstrb);
          if (vif.mon_cb.wlast || (tr.data.size() == tr.beat_count())) begin
            void'(wr_q.pop_front());
            tr.end_time = $time;
            if (tr.data.size() != tr.beat_count())
              `uvm_error("AXI_MON", $sformatf("Write beats=%0d != len+1=%0d addr=0x%010h",
                         tr.data.size(), tr.beat_count(), tr.addr))
            b_q.push_back(tr);
          end
        end
      end

      // ---------------- B channel ----------------
      if (vif.mon_cb.bvalid && vif.mon_cb.bready) begin
        if (b_q.size() == 0) begin
          `uvm_error("AXI_MON", "B response observed without pending write transaction")
        end else begin
          axi_item tr = b_q.pop_front();
          tr.resp = vif.mon_cb.bresp;
          ap.write(tr);
          `uvm_info("AXI_MON", {"DONE ", tr.convert2string()}, UVM_HIGH)
        end
      end

      // ---------------- R channel ----------------
      if (vif.mon_cb.rvalid && vif.mon_cb.rready) begin
        if (rd_q.size() == 0) begin
          `uvm_error("AXI_MON", "R beat observed without pending AR transaction")
        end else begin
          axi_item tr = rd_q[0];
          tr.data.push_back(vif.mon_cb.rdata);
          tr.resp = vif.mon_cb.rresp;
          if (vif.mon_cb.rlast || (tr.data.size() == tr.beat_count())) begin
            void'(rd_q.pop_front());
            tr.end_time = $time;
            if (tr.data.size() != tr.beat_count())
              `uvm_error("AXI_MON", $sformatf("Read beats=%0d != len+1=%0d addr=0x%010h",
                         tr.data.size(), tr.beat_count(), tr.addr))
            ap.write(tr);
            `uvm_info("AXI_MON", {"DONE ", tr.convert2string()}, UVM_HIGH)
          end
        end
      end
    end
  endtask
endclass
