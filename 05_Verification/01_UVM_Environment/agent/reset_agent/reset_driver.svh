// ============================================================================
// Reset driver: drives clk_rst_if.rst_n (active low)
// ============================================================================
class reset_driver extends uvm_driver #(reset_item);
  `uvm_component_utils(reset_driver)

  virtual clk_rst_if vif;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual clk_rst_if)::get(this, "", "clk_rst_vif", vif))
      `uvm_fatal("RST_DRV", "virtual interface clk_rst_vif not found in config_db")
  endfunction

  task run_phase(uvm_phase phase);
    reset_item req;
    vif.rst_n = 1'b0;
    forever begin
      seq_item_port.get_next_item(req);
      `uvm_info("RST_DRV", {"Asserting reset: ", req.convert2string()}, UVM_MEDIUM)
      vif.rst_n = 1'b0;
      repeat (req.hold_cycles) @(posedge vif.clk);
      vif.rst_n = 1'b1;
      repeat (req.post_cycles) @(posedge vif.clk);
      `uvm_info("RST_DRV", "Reset released", UVM_MEDIUM)
      seq_item_port.item_done();
    end
  endtask
endclass
