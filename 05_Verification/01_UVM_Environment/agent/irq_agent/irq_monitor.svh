// ============================================================================
// Interrupt monitor (EV-09)
//   - observes timer_irq[3:0], xx_intc_vld[39:0], PLIC machine external irq
//   - emits source/edge/time/epoch metadata for each observed change
//   - checks xx_intc_vld mapping and knownness
//   - config-aware PLIC checks using probed enable/priority/threshold/
//     pending/in-service/claim/complete state for timer sources 18..21
//     (no fixed-window timer->PLIC propagation assertion)
// ============================================================================
class irq_monitor extends uvm_monitor;
  `uvm_component_utils(irq_monitor)

  irq_agent_cfg cfg;
  virtual irq_if vif;
  uvm_analysis_port #(irq_item) ap;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(irq_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("IRQ_MON", "irq_agent_cfg 'cfg' not found in config_db")
    if (cfg == null || cfg.vif == null)
      `uvm_fatal("IRQ_MON", "irq_agent_cfg.vif is null")
    vif = cfg.vif;
  endfunction

  function void fill_plic_snap(irq_item tr);
    tr.plic_pending  = vif.mon_cb.plic_src_pending;
    tr.plic_enable   = vif.mon_cb.plic_src_enable;
    tr.plic_active   = vif.mon_cb.plic_src_active;
    tr.plic_prio     = vif.mon_cb.plic_src_prio;
    tr.plic_threshold = vif.mon_cb.plic_threshold_m;
    tr.timer_irq_snap = vif.mon_cb.timer_irq;
    tr.plic_me_snap  = vif.mon_cb.plic_core0_me_int;
    tr.plic_claim_id = vif.mon_cb.plic_mclaim_id;
    tr.epoch = (cfg.state != null) ? cfg.state.epoch : 0;
    tr.complete = 1'b1;
  endfunction

  function bit source_eligible(int i);
    bit [4:0] prio_i;
    prio_i = vif.mon_cb.plic_src_prio[i*5 +: 5];
    return vif.mon_cb.plic_src_pending[i] &&
           vif.mon_cb.plic_src_enable[i] &&
           !vif.mon_cb.plic_src_active[i] &&
           (prio_i != 5'd0) &&
           (prio_i > vif.mon_cb.plic_threshold_m);
  endfunction

  task run_phase(uvm_phase phase);
    bit [3:0]  prev_timer = '0;
    bit [39:0] prev_xintc = '0;
    bit        prev_me    = 1'b0;
    bit [3:0]  prev_claim = '0;
    bit [3:0]  prev_cmplt = '0;
    time       prev_time  = 0;
    int        first_changed;
    bit [3:0]  changed_bits;
    int        claim_wait[4];
    int        cmplt_wait[4];

    for (int i = 0; i < 4; i++) begin
      claim_wait[i] = 0;
      cmplt_wait[i] = 0;
    end

    forever begin
      @(vif.mon_cb);
      if (!vif.rst_n) begin
        prev_timer = '0;
        prev_xintc = '0;
        prev_me    = 1'b0;
        prev_claim = '0;
        prev_cmplt = '0;
        prev_time  = $time;
        for (int i = 0; i < 4; i++) begin
          claim_wait[i] = 0;
          cmplt_wait[i] = 0;
        end
        continue;
      end

      // Knownness and convector mapping checks for timer -> concentrator.
      if ($isunknown({vif.mon_cb.timer_irq, vif.mon_cb.xx_intc_vld,
                      vif.mon_cb.plic_core0_me_int}))
        `uvm_error("IRQ_MON_XZ",
          "Unknown X/Z on timer_irq / xx_intc_vld / plic_core0_me_int")
      if (vif.mon_cb.xx_intc_vld[5:2] !== vif.mon_cb.timer_irq ||
          vif.mon_cb.xx_intc_vld[39:6] !== 34'b0 ||
          vif.mon_cb.xx_intc_vld[1:0] !== 2'b00)
        `uvm_error("IRQ_MON_MAP", $sformatf(
          "xx_intc_vld mapping mismatch: xx_intc_vld=0x%010h timer_irq=0x%0h",
          vif.mon_cb.xx_intc_vld, vif.mon_cb.timer_irq))

      // Config-aware PLIC arbitration invariant: a machine external interrupt
      // request must be backed by an enabled pending source with priority
      // above threshold and not already in service.
      if (vif.mon_cb.plic_core0_me_int) begin
        bit any_eligible = 1'b0;
        for (int i = 0; i < 4; i++)
          if (source_eligible(i)) any_eligible = 1'b1;
        if (!any_eligible)
          `uvm_error("IRQ_MON_PLIC_CFG", $sformatf(
            {"plic_core0_me_int high without eligible source: ",
             "pend=0x%0h en=0x%0h act=0x%0h prio=0x%05h th=%0d"},
            vif.mon_cb.plic_src_pending, vif.mon_cb.plic_src_enable,
            vif.mon_cb.plic_src_active, vif.mon_cb.plic_src_prio,
            vif.mon_cb.plic_threshold_m))
      end

      // Delayed claim/complete bookkeeping checks: PLIC internal claim/complete
      // handshakes can take a few cycles to reflect in pending/active probes.
      for (int i = 0; i < 4; i++) begin
        if (claim_wait[i] > 0) begin
          if (vif.mon_cb.plic_src_active[i] && !vif.mon_cb.plic_src_pending[i])
            claim_wait[i] = 0;
          else begin
            claim_wait[i]--;
            if (claim_wait[i] == 0)
              `uvm_error("IRQ_MON_PLIC_CLAIM", $sformatf(
                "source %0d after claim: active=%0b pending=%0b (expected active=1 pending=0)",
                18 + i, vif.mon_cb.plic_src_active[i],
                vif.mon_cb.plic_src_pending[i]))
          end
        end
        if (cmplt_wait[i] > 0) begin
          if (!vif.mon_cb.plic_src_active[i])
            cmplt_wait[i] = 0;
          else begin
            cmplt_wait[i]--;
            if (cmplt_wait[i] == 0)
              `uvm_error("IRQ_MON_PLIC_CMPLT", $sformatf(
                "source %0d still active after complete", 18 + i))
          end
        end
      end

      // Timer irq line edges (both rising and falling, with edge metadata)
      for (int i = 0; i < 4; i++) begin
        if (vif.mon_cb.timer_irq[i] !== prev_timer[i]) begin
          irq_item tr = irq_item::type_id::create("timer_irq_tr");
          tr.kind        = IRQ_TIMER;
          tr.index       = i;
          tr.source_id   = 18 + i;
          tr.value       = {36'b0, vif.mon_cb.timer_irq};
          tr.edge_rise   = vif.mon_cb.timer_irq[i];
          tr.sample_time = $time;
          tr.prev_sample_time = prev_time;
          fill_plic_snap(tr);
          ap.write(tr);
          `uvm_info("IRQ_MON", $sformatf("timer_irq[%0d] %s edge src=%0d epoch=%0d",
                    i, vif.mon_cb.timer_irq[i] ? "rising" : "falling",
                    18 + i, tr.epoch), UVM_HIGH)
        end
      end

      // External interrupt vector changes (rising/falling bits)
      if (vif.mon_cb.xx_intc_vld !== prev_xintc) begin
        irq_item tr = irq_item::type_id::create("xintc_tr");
        changed_bits = vif.mon_cb.xx_intc_vld[5:2] ^ prev_xintc[5:2];
        first_changed = -1;
        for (int i = 0; i < 4; i++)
          if (changed_bits[i] && first_changed < 0) first_changed = i;
        tr.kind        = IRQ_XINTC_VLD;
        tr.index       = (first_changed >= 0) ? first_changed : 0;
        tr.source_id   = (first_changed >= 0) ? (18 + first_changed) : -1;
        tr.value       = vif.mon_cb.xx_intc_vld;
        tr.edge_rise   = ((vif.mon_cb.xx_intc_vld & ~prev_xintc) != 40'b0);
        tr.sample_time = $time;
        tr.prev_sample_time = prev_time;
        fill_plic_snap(tr);
        ap.write(tr);
      end

      // C910 PLIC machine external interrupt edges
      if (vif.mon_cb.plic_core0_me_int !== prev_me) begin
        irq_item tr = irq_item::type_id::create("plic_me_tr");
        tr.kind        = IRQ_PLIC_ME;
        tr.index       = 0;
        tr.source_id   = -1;
        tr.value       = {39'b0, vif.mon_cb.plic_core0_me_int};
        tr.edge_rise   = vif.mon_cb.plic_core0_me_int;
        tr.sample_time = $time;
        tr.prev_sample_time = prev_time;
        fill_plic_snap(tr);
        ap.write(tr);
        `uvm_info("IRQ_MON", $sformatf("PLIC me_int %s edge epoch=%0d",
                  vif.mon_cb.plic_core0_me_int ? "rising" : "falling",
                  tr.epoch), UVM_MEDIUM)
      end

      // PLIC claim/complete pulse events per timer source 18..21
      for (int i = 0; i < 4; i++) begin
        if (vif.mon_cb.plic_claim_vld[i] && !prev_claim[i]) begin
          irq_item tr = irq_item::type_id::create("plic_claim_tr");
          claim_wait[i] = 4;
          tr.kind        = IRQ_PLIC_CLAIM;
          tr.index       = i;
          tr.source_id   = 18 + i;
          tr.value       = {30'b0, vif.mon_cb.plic_mclaim_id};
          tr.edge_rise   = 1'b1;
          tr.sample_time = $time;
          tr.prev_sample_time = prev_time;
          fill_plic_snap(tr);
          ap.write(tr);
          `uvm_info("IRQ_MON", $sformatf("PLIC claim source=%0d id=%0d epoch=%0d",
                   18 + i, vif.mon_cb.plic_mclaim_id, tr.epoch), UVM_MEDIUM)
        end
        if (vif.mon_cb.plic_cmplt_vld[i] && !prev_cmplt[i]) begin
          irq_item tr = irq_item::type_id::create("plic_cmplt_tr");
          cmplt_wait[i] = 4;
          tr.kind        = IRQ_PLIC_COMPLETE;
          tr.index       = i;
          tr.source_id   = 18 + i;
          tr.value       = {30'b0, vif.mon_cb.plic_mclaim_id};
          tr.edge_rise   = 1'b1;
          tr.sample_time = $time;
          tr.prev_sample_time = prev_time;
          fill_plic_snap(tr);
          ap.write(tr);
          `uvm_info("IRQ_MON", $sformatf("PLIC complete source=%0d epoch=%0d",
                   18 + i, tr.epoch), UVM_MEDIUM)
        end
      end

      prev_timer = vif.mon_cb.timer_irq;
      prev_xintc = vif.mon_cb.xx_intc_vld;
      prev_me    = vif.mon_cb.plic_core0_me_int;
      prev_claim = vif.mon_cb.plic_claim_vld;
      prev_cmplt = vif.mon_cb.plic_cmplt_vld;
      prev_time  = $time;
    end
  endtask
endclass
