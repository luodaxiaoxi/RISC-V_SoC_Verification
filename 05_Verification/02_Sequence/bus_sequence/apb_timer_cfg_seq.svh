// ============================================================================
// APB timer configuration / readback sequence
//   Used by standalone Timer APB active bench (EV-10). In the SoC TB the APB
//   master is C firmware and this sequence is not started on the DUT bus.
// ============================================================================
class apb_timer_cfg_seq extends uvm_sequence #(apb_item);
  `uvm_object_utils(apb_timer_cfg_seq)

  rand bit [31:0] load_count;
  rand bit [2:0]  ctrl;
  bit [39:0]      timer_base = SOC_TIMER_BASE;
  bit             do_readback = 1'b1;
  bit [31:0]      rb_load;
  bit [31:0]      rb_ctrl;
  bit [31:0]      rb_current;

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
    if (!req.complete || req.resp != 2'b00)
      `uvm_error("APB_TIMER_SEQ", $sformatf("APB write failed addr=0x%0h", addr))
  endtask

  virtual task read_reg(bit [39:0] addr, output bit [31:0] data);
    apb_item req = apb_item::type_id::create("req");
    start_item(req);
    req.addr  = addr;
    req.write = 1'b0;
    req.data  = 32'h0;
    finish_item(req);
    if (!req.complete || req.resp != 2'b00)
      `uvm_error("APB_TIMER_SEQ", $sformatf("APB read failed addr=0x%0h", addr))
    data = req.data;
  endtask

  virtual task body();
    write_reg(timer_base + TIMER1_LOAD_OFF, load_count);
    write_reg(timer_base + TIMER1_CTRL_OFF, {29'b0, ctrl});
    if (do_readback) begin
      read_reg(timer_base + TIMER1_LOAD_OFF, rb_load);
      read_reg(timer_base + TIMER1_CTRL_OFF, rb_ctrl);
      read_reg(timer_base + TIMER1_CUR_OFF,  rb_current);
    end
  endtask
endclass
