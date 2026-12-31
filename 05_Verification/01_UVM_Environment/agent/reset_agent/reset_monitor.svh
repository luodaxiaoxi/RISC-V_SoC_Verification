// ============================================================================
// Reset monitor: observes clk_rst_if.rst_n edges, assigns TB reset epoch and
// broadcasts RESET_ASSERT / RESET_RELEASE events to the environment.
// Epoch is a TB label only; DUT interfaces have no epoch bits.
// ============================================================================
class reset_monitor extends uvm_monitor;
  `uvm_component_utils(reset_monitor)

  reset_agent_cfg cfg;
  virtual clk_rst_if vif;
  uvm_analysis_port #(reset_item) ap;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(reset_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("RST_MON", "reset_agent_cfg 'cfg' not found in config_db")
    if (cfg == null || cfg.vif == null)
      `uvm_fatal("RST_MON", "reset_agent_cfg.vif is null")
    vif = cfg.vif;
  endfunction

  task run_phase(uvm_phase phase);
    bit prev_rst = 1'b1;
    int unsigned snap_axi = 0;
    int unsigned snap_apb = 0;
    fork
      // Capture in-flight transaction counts at the asynchronous reset edge,
      // before bus monitors clear their pending queues on the next clock.
      begin : reset_edge_sampler
        forever begin
          @(negedge vif.rst_n);
          if ($time > 0 && cfg.state != null) begin
            snap_axi = cfg.state.pending_axi_txns;
            snap_apb = cfg.state.pending_apb_txns;
          end
        end
      end
      begin : reset_clk_monitor
        forever begin
          @(vif.mon_cb);
          if (prev_rst && !vif.mon_cb.rst_n) begin
            reset_item tr = reset_item::type_id::create("rst_assert_ev");
            tr.kind = RESET_ASSERT;
            tr.start_time = $time;
            tr.end_time = $time;
            tr.complete = 1'b1;
            tr.pending_axi = snap_axi;
            tr.pending_apb = snap_apb;
            if (cfg.state != null) begin
              cfg.state.epoch++;
              cfg.state.reset_events++;
              tr.epoch = cfg.state.epoch;
            end else begin
              tr.epoch = 0;
            end
            ap.write(tr);
            `uvm_info("RST_MON", $sformatf(
              "Reset ASSERT observed epoch=%0d in_flight_axi=%0d in_flight_apb=%0d",
              tr.epoch, tr.pending_axi, tr.pending_apb), UVM_MEDIUM)
          end else if (!prev_rst && vif.mon_cb.rst_n) begin
            reset_item tr = reset_item::type_id::create("rst_release_ev");
            tr.kind = RESET_RELEASE;
            tr.start_time = $time;
            tr.end_time = $time;
            tr.complete = 1'b1;
            tr.epoch = (cfg.state != null) ? cfg.state.epoch : 0;
            ap.write(tr);
            `uvm_info("RST_MON", $sformatf("Reset RELEASE observed epoch=%0d", tr.epoch), UVM_MEDIUM)
          end
          prev_rst = vif.mon_cb.rst_n;
        end
      end
    join
  endtask
endclass
