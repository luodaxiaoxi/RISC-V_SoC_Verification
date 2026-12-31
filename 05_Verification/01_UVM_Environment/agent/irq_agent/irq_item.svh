// ============================================================================
// Interrupt observation item (EV-09)
//   Carries source identity, edge direction, sample/previous time, reset epoch
//   and PLIC context snapshots (pending/enable/in-service/priority/threshold)
//   so config-aware checks and coverage can consume observed IRQ activity.
// ============================================================================
typedef enum int {
  IRQ_TIMER         = 0,
  IRQ_XINTC_VLD     = 1,
  IRQ_PLIC_ME       = 2,
  IRQ_PLIC_CLAIM    = 3,
  IRQ_PLIC_COMPLETE = 4
} irq_kind_e;

class irq_item extends uvm_sequence_item;
  `uvm_object_utils(irq_item)

  irq_kind_e   kind;
  int          index;          // timer/PLIC-source offset 0..3 where applicable
  int          source_id;      // observed source identifier (PLIC source 18..21)
  bit [39:0]   value;          // sampled vector value
  bit          edge_rise;      // 1 = rising edge, 0 = falling edge
  time         sample_time;
  time         prev_sample_time;
  int unsigned epoch;
  bit          complete;
  bit          canceled;

  // PLIC context snapshot at sample time (4 timer sources 18..21)
  bit [3:0]    plic_pending;
  bit [3:0]    plic_enable;
  bit [3:0]    plic_active;
  bit [19:0]   plic_prio;      // 4 x 5-bit priorities, source 18+i at [i*5+:5]
  bit [4:0]    plic_threshold;
  bit [3:0]    timer_irq_snap;
  bit          plic_me_snap;
  bit [9:0]    plic_claim_id;

  function new(string name = "irq_item");
    super.new(name);
    sample_time = 0;
    prev_sample_time = 0;
    epoch = 0;
    complete = 1'b0;
    canceled = 1'b0;
    edge_rise = 1'b0;
    source_id = -1;
    index = 0;
    value = '0;
    plic_pending = '0;
    plic_enable = '0;
    plic_active = '0;
    plic_prio = '0;
    plic_threshold = '0;
    timer_irq_snap = '0;
    plic_me_snap = 1'b0;
    plic_claim_id = '0;
  endfunction

  virtual function void do_copy(uvm_object rhs);
    irq_item rhs_;
    super.do_copy(rhs);
    if (!$cast(rhs_, rhs))
      `uvm_fatal("IRQ_ITEM", "do_copy: rhs is not irq_item")
    kind = rhs_.kind;
    index = rhs_.index;
    source_id = rhs_.source_id;
    value = rhs_.value;
    edge_rise = rhs_.edge_rise;
    sample_time = rhs_.sample_time;
    prev_sample_time = rhs_.prev_sample_time;
    epoch = rhs_.epoch;
    complete = rhs_.complete;
    canceled = rhs_.canceled;
    plic_pending = rhs_.plic_pending;
    plic_enable = rhs_.plic_enable;
    plic_active = rhs_.plic_active;
    plic_prio = rhs_.plic_prio;
    plic_threshold = rhs_.plic_threshold;
    timer_irq_snap = rhs_.timer_irq_snap;
    plic_me_snap = rhs_.plic_me_snap;
    plic_claim_id = rhs_.plic_claim_id;
  endfunction

  virtual function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    irq_item rhs_;
    bit eq;
    eq = super.do_compare(rhs, comparer);
    if (!$cast(rhs_, rhs)) return 1'b0;
    eq &= (kind == rhs_.kind) && (index == rhs_.index) &&
          (source_id == rhs_.source_id) && (value == rhs_.value) &&
          (edge_rise == rhs_.edge_rise) &&
          (sample_time == rhs_.sample_time) &&
          (prev_sample_time == rhs_.prev_sample_time) &&
          (epoch == rhs_.epoch) && (complete == rhs_.complete) &&
          (canceled == rhs_.canceled) &&
          (plic_pending == rhs_.plic_pending) &&
          (plic_enable == rhs_.plic_enable) &&
          (plic_active == rhs_.plic_active) &&
          (plic_prio == rhs_.plic_prio) &&
          (plic_threshold == rhs_.plic_threshold) &&
          (timer_irq_snap == rhs_.timer_irq_snap) &&
          (plic_me_snap == rhs_.plic_me_snap) &&
          (plic_claim_id == rhs_.plic_claim_id);
    return eq;
  endfunction

  function string convert2string();
    return $sformatf({"IRQ kind=%s idx=%0d src=%0d value=0x%010h rise=%0b ",
                      "t=%0t prev_t=%0t epoch=%0d complete=%0b canceled=%0b ",
                      "plic_pend=0x%0h en=0x%0h act=0x%0h prio=0x%05h th=%0d"},
                     kind.name(), index, source_id, value, edge_rise,
                     sample_time, prev_sample_time, epoch, complete, canceled,
                     plic_pending, plic_enable, plic_active, plic_prio,
                     plic_threshold);
  endfunction
endclass
