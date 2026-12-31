// ============================================================================
// Reset sequence item / reset event
// ============================================================================
typedef enum int {
  RESET_REQ     = 0,   // request item to reset_driver
  RESET_ASSERT  = 1,   // monitored reset assertion event
  RESET_RELEASE = 2    // monitored reset release event
} reset_kind_e;

class reset_item extends uvm_sequence_item;
  `uvm_object_utils(reset_item)

  rand int unsigned hold_cycles;   // cycles reset is kept asserted
  int unsigned      post_cycles;   // idle cycles after reset deassert
  int unsigned      epoch;         // TB reset epoch label
  reset_kind_e      kind;
  time              start_time;
  time              end_time;
  bit               complete;
  bit               canceled;
  int unsigned      pending_axi;   // in-flight snapshot at assert (coverage)
  int unsigned      pending_apb;

  constraint c_default {
    hold_cycles inside {[8:64]};
    post_cycles == 0;
  }

  function new(string name = "reset_item");
    super.new(name);
    hold_cycles = 20;
    post_cycles = 0;
    epoch       = 0;
    kind        = RESET_REQ;
    start_time  = 0;
    end_time    = 0;
    complete    = 1'b0;
    canceled    = 1'b0;
    pending_axi = 0;
    pending_apb = 0;
  endfunction

  virtual function void do_copy(uvm_object rhs);
    reset_item rhs_;
    super.do_copy(rhs);
    if (!$cast(rhs_, rhs))
      `uvm_fatal("RESET_ITEM", "do_copy: rhs is not reset_item")
    hold_cycles = rhs_.hold_cycles;
    post_cycles = rhs_.post_cycles;
    epoch       = rhs_.epoch;
    kind        = rhs_.kind;
    start_time  = rhs_.start_time;
    end_time    = rhs_.end_time;
    complete    = rhs_.complete;
    canceled    = rhs_.canceled;
    pending_axi = rhs_.pending_axi;
    pending_apb = rhs_.pending_apb;
  endfunction

  virtual function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    reset_item rhs_;
    bit eq;
    eq = super.do_compare(rhs, comparer);
    if (!$cast(rhs_, rhs)) return 1'b0;
    eq &= (hold_cycles == rhs_.hold_cycles) &&
          (post_cycles == rhs_.post_cycles) &&
          (epoch == rhs_.epoch) &&
          (kind == rhs_.kind) &&
          (start_time == rhs_.start_time) &&
          (end_time == rhs_.end_time) &&
          (complete == rhs_.complete) &&
          (canceled == rhs_.canceled) &&
          (pending_axi == rhs_.pending_axi) &&
          (pending_apb == rhs_.pending_apb);
    return eq;
  endfunction

  function string convert2string();
    return $sformatf("RESET kind=%s hold_cycles=%0d post_cycles=%0d epoch=%0d complete=%0b canceled=%0b",
                     kind.name(), hold_cycles, post_cycles, epoch,
                     complete, canceled);
  endfunction
endclass
