// ============================================================================
// Smoke virtual sequence: reset -> wait firmware PASS
// ============================================================================
class soc_smoke_vseq extends soc_base_vseq;
  `uvm_object_utils(soc_smoke_vseq)

  int unsigned reset_hold_cycles = 20;

  function new(string name = "soc_smoke_vseq");
    super.new(name);
  endfunction

  virtual task body();
    bit pass;
    run_reset(reset_hold_cycles);
    wait_fw_done(pass);
    wait_cycles(10);
  endtask
endclass
