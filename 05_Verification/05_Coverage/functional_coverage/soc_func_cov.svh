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
    }
    cp_timer_idx: coverpoint idx iff (kind == IRQ_TIMER) {
      bins t0 = {0};
      bins t1 = {1};
      bins t2 = {2};
      bins t3 = {3};
    }
  endgroup

  function new(string name = "soc_func_cov");
    super.new(name);
    cg_fw  = new();
    cg_irq = new();
  endfunction
endclass
