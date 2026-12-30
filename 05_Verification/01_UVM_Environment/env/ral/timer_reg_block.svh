// ============================================================================
// UVM RAL model for the APB timer (04_RTL/peripheral/timer.v)
//   base 0x1001_1000, 4 channels with 0x14-byte stride:
//     +0x00 load, +0x04 current, +0x08 ctrl, +0x0c clear(RO, read-to-clear),
//     +0x10 status
//   global: 0xa0 timer_int summary, 0xa4 clear-all, 0xa8 raw status
// ============================================================================
class timer_reg extends uvm_reg;
  `uvm_object_utils(timer_reg)

  rand uvm_reg_field value;

  function new(string name = "timer_reg");
    super.new(name, 32, UVM_NO_COVERAGE);
  endfunction

  virtual function void build(string access = "RW");
    value = uvm_reg_field::type_id::create("value");
    value.configure(this, 32, 0, access, 0, 32'h0, 1, 0, 0);
  endfunction
endclass

class timer_reg_block extends uvm_reg_block;
  `uvm_object_utils(timer_reg_block)

  timer_reg t1_load, t1_cur, t1_ctrl, t1_clear, t1_status;
  timer_reg t2_load, t2_cur, t2_ctrl, t2_clear, t2_status;
  timer_reg t3_load, t3_cur, t3_ctrl, t3_clear, t3_status;
  timer_reg t4_load, t4_cur, t4_ctrl, t4_clear, t4_status;
  timer_reg raw_all, clr_all, int_summary;

  function new(string name = "timer_reg_block");
    super.new(name, UVM_NO_COVERAGE);
  endfunction

  local function timer_reg make_reg(string name, uvm_reg_addr_t addr, string access);
    timer_reg r = timer_reg::type_id::create(name);
    r.configure(this, null, "");
    r.build(access);
    default_map.add_reg(r, addr, access);
    return r;
  endfunction

  virtual function void build();
    default_map = create_map("default_map", 0, 4, UVM_LITTLE_ENDIAN);

    // Channel base addresses: 0x00, 0x14, 0x28, 0x3c
    t1_load   = make_reg("t1_load",   SOC_TIMER_BASE + 40'h00, "RW");
    t1_cur    = make_reg("t1_cur",    SOC_TIMER_BASE + 40'h04, "RO");
    t1_ctrl   = make_reg("t1_ctrl",   SOC_TIMER_BASE + 40'h08, "RW");
    t1_clear  = make_reg("t1_clear",  SOC_TIMER_BASE + 40'h0c, "RO");
    t1_status = make_reg("t1_status", SOC_TIMER_BASE + 40'h10, "RO");

    t2_load   = make_reg("t2_load",   SOC_TIMER_BASE + 40'h14, "RW");
    t2_cur    = make_reg("t2_cur",    SOC_TIMER_BASE + 40'h18, "RO");
    t2_ctrl   = make_reg("t2_ctrl",   SOC_TIMER_BASE + 40'h1c, "RW");
    t2_clear  = make_reg("t2_clear",  SOC_TIMER_BASE + 40'h20, "RO");
    t2_status = make_reg("t2_status", SOC_TIMER_BASE + 40'h24, "RO");

    t3_load   = make_reg("t3_load",   SOC_TIMER_BASE + 40'h28, "RW");
    t3_cur    = make_reg("t3_cur",    SOC_TIMER_BASE + 40'h2c, "RO");
    t3_ctrl   = make_reg("t3_ctrl",   SOC_TIMER_BASE + 40'h30, "RW");
    t3_clear  = make_reg("t3_clear",  SOC_TIMER_BASE + 40'h34, "RO");
    t3_status = make_reg("t3_status", SOC_TIMER_BASE + 40'h38, "RO");

    t4_load   = make_reg("t4_load",   SOC_TIMER_BASE + 40'h3c, "RW");
    t4_cur    = make_reg("t4_cur",    SOC_TIMER_BASE + 40'h40, "RO");
    t4_ctrl   = make_reg("t4_ctrl",   SOC_TIMER_BASE + 40'h44, "RW");
    t4_clear  = make_reg("t4_clear",  SOC_TIMER_BASE + 40'h48, "RO");
    t4_status = make_reg("t4_status", SOC_TIMER_BASE + 40'h4c, "RO");

    int_summary = make_reg("int_summary", SOC_TIMER_BASE + 40'hA0, "RO");
    clr_all     = make_reg("clr_all",     SOC_TIMER_BASE + 40'hA4, "RO");
    raw_all     = make_reg("raw_all",     SOC_TIMER_BASE + 40'hA8, "RO");

    lock_model();
  endfunction
endclass
