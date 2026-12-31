// ============================================================================
// Environment configuration / transaction selftest (EV-03)
//   - verifies typed per-agent cfg isolation (two AXI agents use distinct VIFs)
//   - verifies item copy/compare/clone deep-copy semantics
//   - runs the normal smoke firmware flow as well
// ============================================================================
class soc_env_selftest extends soc_base_test;
  `uvm_component_utils(soc_env_selftest)

  axi_agent     aux_axi_agt;
  axi_agent_cfg aux_axi_cfg;
  virtual axi_if alt_vif;

  function new(string name = "soc_env_selftest", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_cfg();
    cfg.expect_axi_activity = 1'b1;
    cfg.check_addr_ranges   = 1'b1;
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual axi_if)::get(this, "", "axi_vif_alt", alt_vif))
      `uvm_fatal("ENV_SELFTEST", "axi_vif_alt not found in config_db")
    aux_axi_cfg = axi_agent_cfg::type_id::create("aux_axi_cfg");
    aux_axi_cfg.vif = alt_vif;
    uvm_config_db#(axi_agent_cfg)::set(this, "aux_axi_agt", "cfg", aux_axi_cfg);
    aux_axi_agt = axi_agent::type_id::create("aux_axi_agt", this);
  endfunction

  function void check_items();
    axi_item a, b, c;
    apb_item pa, pb;
    reset_item ra, rb;
    a = axi_item::type_id::create("a");
    a.dir = AXI_READ;
    a.addr = 40'h0004_0000;
    a.id = 8'h5a;
    a.len = 1;
    a.size = 3'd4;
    a.burst = 2'b01;
    a.data.push_back(128'h1111);
    a.data.push_back(128'h2222);
    a.strb.push_back(16'hffff);
    a.strb.push_back(16'h00ff);
    a.resp_q.push_back(2'b00);
    a.resp_q.push_back(2'b10);
    a.last_q.push_back(1'b0);
    a.last_q.push_back(1'b1);
    a.wid_q.push_back(8'h11);
    a.wid_q.push_back(8'h22);
    a.epoch = 3;
    a.complete = 1'b1;
    a.start_time = 10;
    a.end_time = 20;

    b = axi_item::type_id::create("b");
    b.copy(a);
    if (!b.compare(a))
      `uvm_error("ENV_SELFTEST", "axi_item copy/compare mismatch")
    // Mutating copy must not affect original.
    b.data[0] = 128'hdead;
    b.resp_q[1] = 2'b00;
    b.last_q[0] = 1'b1;
    b.wid_q[0] = 8'hff;
    if (a.data[0] == b.data[0] || a.resp_q[1] == b.resp_q[1] ||
        a.last_q[0] == b.last_q[0] || a.wid_q[0] == b.wid_q[0])
      `uvm_error("ENV_SELFTEST", "axi_item copy is not a deep copy")

    if (!$cast(c, a.clone()))
      `uvm_error("ENV_SELFTEST", "axi_item clone cast failed")
    else begin
      if (!c.compare(a))
        `uvm_error("ENV_SELFTEST", "axi_item clone/compare mismatch")
      c.data[1] = 128'hbeef;
      if (a.data[1] == c.data[1])
        `uvm_error("ENV_SELFTEST", "axi_item clone shares dynamic data")
    end

    pa = apb_item::type_id::create("pa");
    pa.addr = 40'h1001_1000;
    pa.write = 1'b0;
    pa.data = 32'h1234_5678;
    pa.epoch = 2;
    pa.complete = 1'b1;
    pb = apb_item::type_id::create("pb");
    pb.copy(pa);
    if (!pb.compare(pa))
      `uvm_error("ENV_SELFTEST", "apb_item copy/compare mismatch")
    pb.data = 32'h0;
    if (pa.data == pb.data)
      `uvm_error("ENV_SELFTEST", "apb_item copy shares data")

    ra = reset_item::type_id::create("ra");
    ra.hold_cycles = 12;
    ra.epoch = 4;
    ra.complete = 1'b1;
    rb = reset_item::type_id::create("rb");
    rb.copy(ra);
    if (!rb.compare(ra))
      `uvm_error("ENV_SELFTEST", "reset_item copy/compare mismatch")
  endfunction

  function void check_vifs();
    if (env == null || env.axi_agt == null || aux_axi_agt == null)
      `uvm_error("ENV_SELFTEST", "axi agents missing")
    if (env.axi_agt.cfg != cfg.axi_cfg)
      `uvm_error("ENV_SELFTEST", "main axi agent cfg association wrong")
    if (aux_axi_agt.cfg != aux_axi_cfg)
      `uvm_error("ENV_SELFTEST", "aux axi agent cfg association wrong")
    if (env.axi_agt.cfg == aux_axi_agt.cfg)
      `uvm_error("ENV_SELFTEST", "two axi agents share one cfg object")
    if (env.axi_agt.mon.cfg != cfg.axi_cfg ||
        aux_axi_agt.mon.cfg != aux_axi_cfg)
      `uvm_error("ENV_SELFTEST", "monitor cfg association wrong")
    if (env.axi_agt.mon.vif.if_id != 1)
      `uvm_error("ENV_SELFTEST", $sformatf("main axi agent VIF if_id=%0d exp=1",
                 env.axi_agt.mon.vif.if_id))
    if (aux_axi_agt.mon.vif.if_id != 2)
      `uvm_error("ENV_SELFTEST", $sformatf("aux axi agent VIF if_id=%0d exp=2",
                 aux_axi_agt.mon.vif.if_id))
  endfunction

  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    check_items();
    check_vifs();
    `uvm_info("ENV_SELFTEST", "EV-03 cfg/VIF/item selftest checks complete", UVM_LOW)
  endfunction
endclass
