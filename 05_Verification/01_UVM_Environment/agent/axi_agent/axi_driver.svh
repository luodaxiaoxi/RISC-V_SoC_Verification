// ============================================================================
// Active AXI master driver - ONLY for standalone IP benches (EV-10).
// Drives AR/AW/W master channels, samples R/B responses; uses negedge drive
// and posedge mon_cb sampling. Not instantiated for the SoC TB (CPU is master).
// ============================================================================
class axi_driver extends uvm_driver #(axi_item);
  `uvm_component_utils(axi_driver)

  axi_agent_cfg cfg;
  virtual axi_if vif;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(axi_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("AXI_DRV", "axi_agent_cfg 'cfg' not found in config_db")
    if (cfg == null || cfg.vif == null)
      `uvm_fatal("AXI_DRV", "axi_agent_cfg.vif is null")
    if (cfg.active != UVM_ACTIVE || !cfg.allow_active)
      `uvm_fatal("AXI_DRV", "axi_driver is only allowed in standalone active IP benches")
    vif = cfg.vif;
  endfunction

  task drive_master_idle();
    vif.arvalid = 1'b0;
    vif.awvalid = 1'b0;
    vif.wvalid  = 1'b0;
    vif.bready  = 1'b0;
    vif.rready  = 1'b0;
  endtask

  task run_phase(uvm_phase phase);
    axi_item req;
    drive_master_idle();
    forever begin
      seq_item_port.get_next_item(req);
      req.complete = 1'b0;
      req.canceled = 1'b0;
      if (req.dir == AXI_READ)
        do_read(req);
      else
        do_write(req);
      seq_item_port.item_done();
    end
  endtask

  task do_read(axi_item req);
    int unsigned beats = 0;
    req.data.delete();
    req.strb.delete();
    req.resp_q.delete();
    req.last_q.delete();
    req.wid_q.delete();
    req.resp = 2'b00;

    @(negedge vif.clk);
    vif.araddr  = req.addr;
    vif.arid    = req.id;
    vif.arlen   = req.len;
    vif.arsize  = req.size;
    vif.arburst = req.burst;
    vif.arprot  = req.prot;
    vif.arcache = req.cache;
    vif.arlock  = req.lock;
    vif.arvalid = 1'b1;
    forever begin
      @(vif.mon_cb);
      if (vif.mon_cb.arready) break;
    end
    @(negedge vif.clk);
    vif.arvalid = 1'b0;
    vif.rready  = 1'b1;

    while (beats < (int'(req.len) + 1)) begin
      @(vif.mon_cb);
      if (vif.mon_cb.rvalid && vif.mon_cb.rready) begin
        req.data.push_back(vif.mon_cb.rdata);
        req.resp_q.push_back(vif.mon_cb.rresp);
        req.last_q.push_back(vif.mon_cb.rlast);
        if (vif.mon_cb.rresp != 2'b00 && req.resp == 2'b00)
          req.resp = vif.mon_cb.rresp;
        beats++;
        if (vif.mon_cb.rlast) break;
      end
    end
    @(negedge vif.clk);
    vif.rready = 1'b0;
    req.end_time = $time;
    req.complete = 1'b1;
  endtask

  task do_write(axi_item req);
    @(negedge vif.clk);
    vif.awaddr  = req.addr;
    vif.awid    = req.id;
    vif.awlen   = req.len;
    vif.awsize  = req.size;
    vif.awburst = req.burst;
    vif.awprot  = req.prot;
    vif.awcache = req.cache;
    vif.awlock  = req.lock;
    vif.awvalid = 1'b1;
    forever begin
      @(vif.mon_cb);
      if (vif.mon_cb.awready) break;
    end
    @(negedge vif.clk);
    vif.awvalid = 1'b0;

    // Optional decoupling delay between AW acceptance and first W beat
    repeat (req.aw_to_w_delay_cycles) @(negedge vif.clk);

    for (int unsigned b = 0; b <= req.len; b++) begin
      bit [127:0] d = (b < req.data.size()) ? req.data[b] : 128'h0;
      bit [15:0]  s = (b < req.strb.size()) ? req.strb[b] : 16'hffff;
      vif.wdata  = d;
      vif.wstrb  = s;
      vif.wlast  = (b == req.len);
      vif.wid    = req.id;
      vif.wvalid = 1'b1;
      forever begin
        @(vif.mon_cb);
        if (vif.mon_cb.wready) break;
      end
      @(negedge vif.clk);
      vif.wvalid = 1'b0;
    end

    vif.bready = 1'b1;
    forever begin
      @(vif.mon_cb);
      if (vif.mon_cb.bvalid) break;
    end
    req.resp = vif.mon_cb.bresp;
    req.resp_q.push_back(vif.mon_cb.bresp);
    @(negedge vif.clk);
    vif.bready = 1'b0;
    req.end_time = $time;
    req.complete = 1'b1;
  endtask
endclass
