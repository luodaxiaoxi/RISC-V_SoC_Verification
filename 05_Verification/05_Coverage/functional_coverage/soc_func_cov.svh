// ============================================================================
// SoC functional scenario coverage
// ============================================================================
class soc_func_cov extends uvm_object;
  `uvm_object_utils(soc_func_cov)

  covergroup cg_fw with function sample(bit fw_pass, int unsigned timer_irqs,
                                        int unsigned apb_timer_ops, bit plic_seen);
    option.per_instance = 1;
    cp_fw_result: coverpoint fw_pass {
      bins pass = {1'b1};
      bins fail = {1'b0};
    }
    cp_timer_irq: coverpoint timer_irqs {
      bins none = {0};
      bins one  = {1};
      bins many = {[2:$]};
    }
    cp_apb_ops: coverpoint apb_timer_ops {
      bins none = {0};
      bins some = {[1:5]};
      bins many = {[6:$]};
    }
    cp_plic: coverpoint plic_seen {
      bins seen = {1'b1};
    }
  endgroup

  covergroup cg_irq with function sample(irq_kind_e kind, int idx);
    option.per_instance = 1;
    cp_kind: coverpoint kind {
      bins timer = {IRQ_TIMER};
      bins xintc = {IRQ_XINTC_VLD};
      bins plic  = {IRQ_PLIC_ME};
      bins claim = {IRQ_PLIC_CLAIM};
      bins complete = {IRQ_PLIC_COMPLETE};
    }
    cp_timer_idx: coverpoint idx iff (kind == IRQ_TIMER) {
      bins t0 = {0};
      bins t1 = {1};
      bins t2 = {2};
      bins t3 = {3};
    }
  endgroup

  // EV-09 PLIC source/config coverage for timer sources 18..21
  covergroup cg_plic with function sample(irq_kind_e kind, int src_id,
                                          bit pending, bit enable, bit active,
                                          bit [4:0] prio, bit [4:0] thresh);
    option.per_instance = 1;
    cp_src: coverpoint src_id {
      bins timer_src[] = {[18:21]};
    }
    cp_event: coverpoint kind {
      bins timer_irq = {IRQ_TIMER};
      bins plic_me   = {IRQ_PLIC_ME};
      bins claim     = {IRQ_PLIC_CLAIM};
      bins complete  = {IRQ_PLIC_COMPLETE};
    }
    cp_pending: coverpoint pending { bins clear_ = {0}; bins set_ = {1}; }
    cp_enable:  coverpoint enable  { bins off = {0}; bins on = {1}; }
    cp_active:  coverpoint active  { bins idle = {0}; bins inservice = {1}; }
    cp_prio_above_th: coverpoint (prio > thresh) {
      bins below_or_equal = {0};
      bins above = {1};
    }
    cx_src_event: cross cp_src, cp_event;
  endgroup

  // EV-11 reset lifecycle coverage: assert/release, epoch, in-flight traffic
  covergroup cg_reset with function sample(reset_kind_e kind, int unsigned epoch,
                                           bit axi_pending, bit apb_pending);
    option.per_instance = 1;
    cp_kind: coverpoint kind {
      bins assert_ev  = {RESET_ASSERT};
      bins release_ev = {RESET_RELEASE};
    }
    cp_epoch: coverpoint epoch {
      bins first = {1};
      bins multi = {[2:$]};
    }
    cp_axi_pending: coverpoint axi_pending iff (kind == RESET_ASSERT) {
      bins idle     = {0};
      bins in_flight = {1};
    }
    cp_apb_pending: coverpoint apb_pending iff (kind == RESET_ASSERT) {
      bins idle     = {0};
      bins in_flight = {1};
    }
  endgroup

  function new(string name = "soc_func_cov");
    super.new(name);
    cg_fw    = new();
    cg_irq   = new();
    cg_plic  = new();
    cg_reset = new();
  endfunction
endclass
