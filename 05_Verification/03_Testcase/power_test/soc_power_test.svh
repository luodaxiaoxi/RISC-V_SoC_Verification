// ============================================================================
// Power test placeholder: the minimal SoC has no low_power block / UPF.
// Runs the smoke firmware flow and prints a roadmap note.
// ============================================================================
class soc_power_test extends soc_base_test;
  `uvm_component_utils(soc_power_test)

  function new(string name = "soc_power_test", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  virtual function void configure_cfg();
    cfg.has_power = 1'b0;
    cfg.expect_axi_activity = 1'b1;
  endfunction

  task run_phase(uvm_phase phase);
    `uvm_info("POWER_TEST", "Minimal SoC has no low-power/UPF logic; running smoke flow as placeholder", UVM_LOW)
    super.run_phase(phase);
  endtask
endclass
