// ============================================================================
// Reset sequence: sends one reset_item to the reset driver
// ============================================================================
class soc_reset_seq extends uvm_sequence #(reset_item);
  `uvm_object_utils(soc_reset_seq)

  int unsigned hold_cycles = 20;
  int unsigned post_cycles = 0;

  function new(string name = "soc_reset_seq");
    super.new(name);
  endfunction

  virtual task body();
    reset_item req = reset_item::type_id::create("req");
    start_item(req);
    req.hold_cycles = hold_cycles;
    req.post_cycles = post_cycles;
    finish_item(req);
  endtask
endclass
