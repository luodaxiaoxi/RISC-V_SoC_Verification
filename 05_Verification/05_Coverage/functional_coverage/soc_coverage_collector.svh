// ============================================================================
// Coverage collector: subscribes to monitor analysis ports and samples all
// protocol / functional / cross covergroups.
// ============================================================================
`uvm_analysis_imp_decl(_cov_axi)
`uvm_analysis_imp_decl(_cov_apb)
`uvm_analysis_imp_decl(_cov_irq)
`uvm_analysis_imp_decl(_cov_reset)

class soc_coverage_collector extends uvm_component;
  `uvm_component_utils(soc_coverage_collector)

  uvm_analysis_imp_cov_axi #(axi_item, soc_coverage_collector) axi_imp;
  uvm_analysis_imp_cov_apb #(apb_item, soc_coverage_collector) apb_imp;
  uvm_analysis_imp_cov_irq #(irq_item, soc_coverage_collector) irq_imp;
  uvm_analysis_imp_cov_reset #(reset_item, soc_coverage_collector) reset_imp;

  axi_cov      m_axi_cov;
  apb_cov      m_apb_cov;
  cross_cov    m_cross_cov;
  soc_func_cov m_func_cov;

  soc_shared_state state;
  bit enable_coverage = 1'b1;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    axi_imp = new("axi_imp", this);
    apb_imp = new("apb_imp", this);
    irq_imp = new("irq_imp", this);
    reset_imp = new("reset_imp", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    m_axi_cov   = axi_cov::type_id::create("m_axi_cov");
    m_apb_cov   = apb_cov::type_id::create("m_apb_cov");
    m_cross_cov = cross_cov::type_id::create("m_cross_cov");
    m_func_cov  = soc_func_cov::type_id::create("m_func_cov");
  endfunction

  function void write_cov_axi(axi_item tr);
    if (!enable_coverage) return;
    m_axi_cov.sample_item(tr);
    m_cross_cov.sample_axi(tr);
  endfunction

  function void write_cov_apb(apb_item tr);
    if (!enable_coverage) return;
    m_apb_cov.sample_item(tr);
    m_cross_cov.sample_apb(tr);
  endfunction

  function void write_cov_irq(irq_item tr);
    if (!enable_coverage) return;
    m_func_cov.cg_irq.sample(tr.kind, tr.index);
    if (tr.kind == IRQ_PLIC_ME && tr.edge_rise) begin
      // Sample PLIC me_int event against each pending+enabled timer source
      // context so the source x event cross records actual PLIC delivery.
      for (int i = 0; i < 4; i++) begin
        if (tr.plic_pending[i] && tr.plic_enable[i]) begin
          m_func_cov.cg_plic.sample(tr.kind, 18 + i,
                                    tr.plic_pending[i], tr.plic_enable[i],
                                    tr.plic_active[i],
                                    tr.plic_prio[i*5 +: 5], tr.plic_threshold);
        end
      end
    end else if (tr.source_id >= 18 && tr.source_id <= 21) begin
      int off = tr.source_id - 18;
      m_func_cov.cg_plic.sample(tr.kind, tr.source_id,
                                tr.plic_pending[off], tr.plic_enable[off],
                                tr.plic_active[off],
                                tr.plic_prio[off*5 +: 5], tr.plic_threshold);
    end
  endfunction

  function void write_cov_reset(reset_item tr);
    if (!enable_coverage) return;
    m_func_cov.cg_reset.sample(tr.kind, tr.epoch,
      (tr.pending_axi > 0), (tr.pending_apb > 0));
  endfunction

  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (state != null && enable_coverage && state.fw_done)
      m_func_cov.cg_fw.sample(state.fw_pass, state.timer_irq_cnt[0],
                              state.apb_timer_ops, (state.plic_me_cnt > 0));
  endfunction
endclass
