// ============================================================================
// APB timer config sequence TEMPLATE
//
// NOTE: In the minimal SoC the APB master is the CPU firmware; the APB agent
// is passive. This sequence is kept as a template for when an active APB
// master agent (with driver/sequencer) is added to the environment.
// It demonstrates the standard UVM sequence pattern: start_item/finish_item.
// ============================================================================
class apb_timer_cfg_seq extends uvm_sequence #(apb_item);
  `uvm_object_utils(apb_timer_cfg_seq)

  rand bit [31:0] load_count;
  rand bit [2:0]  ctrl;
  bit [39:0]      timer_base = SOC_TIMER_BASE;

  function new(string name = "apb_timer_cfg_seq");
    super.new(name);
    load_count = 32'd200;
    ctrl       = 3'b111;
  endfunction

  virtual task write_reg(bit [39:0] addr, bit [31:0] data);
    apb_item req = apb_item::type_id::create("req");
    start_item(req);
    req.addr  = addr;
    req.write = 1'b1;
    req.data  = data;
    finish_item(req);
  endtask

  virtual task body();
    write_reg(timer_base + TIMER1_LOAD_OFF, load_count);
    write_reg(timer_base + TIMER1_CTRL_OFF, {29'b0, ctrl});
  endtask
endclass
