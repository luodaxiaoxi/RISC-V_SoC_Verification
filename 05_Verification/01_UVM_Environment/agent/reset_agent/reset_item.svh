// ============================================================================
// Reset sequence item
// ============================================================================
class reset_item extends uvm_sequence_item;
  `uvm_object_utils(reset_item)

  rand int unsigned hold_cycles;   // cycles reset is kept asserted
  int unsigned      post_cycles;   // idle cycles after reset deassert

  constraint c_default {
    hold_cycles inside {[8:64]};
    post_cycles == 0;
  }

  function new(string name = "reset_item");
    super.new(name);
    hold_cycles = 20;
    post_cycles = 0;
  endfunction

  function string convert2string();
    return $sformatf("RESET hold_cycles=%0d post_cycles=%0d", hold_cycles, post_cycles);
  endfunction
endclass
