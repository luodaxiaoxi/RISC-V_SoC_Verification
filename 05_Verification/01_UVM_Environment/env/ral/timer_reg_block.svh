// ============================================================================
// Accurate UVM RAL model for the APB timer (04_RTL/peripheral/timer.v) - EV-08
//   base 0x1001_1000, 4 channels with 0x14-byte stride:
//     +0x00 LOAD_COUNT    RW reset 0
//     +0x04 CURRENT_VALUE RO reset 0xffffffff volatile
//     +0x08 CTRL          RW bits [2:0]: EN, MODE, INT_MASK reset 0
//     +0x0c INT_CLEAR     RO reset 0, read returns 0 and clears raw status
//     +0x10 INT_STATUS    RO bit0 raw pending && !mask reset 0 volatile
//   global (paddr[7:2]):
//     0xa0 TIMER_INT summary (bits [3:0]), 0xa4 CLEAR_ALL (read 0 -> clear),
//     0xa8 RAW_STATUS (bits [3:0])
// ============================================================================
class timer_load_reg extends uvm_reg;
  `uvm_object_utils(timer_load_reg)
  rand uvm_reg_field load;
  function new(string name = "timer_load_reg");
    super.new(name, 32, UVM_NO_COVERAGE);
  endfunction
  virtual function void build();
    load = uvm_reg_field::type_id::create("load");
    load.configure(this, 32, 0, "RW", 0, 32'h0, 1, 1, 0);
  endfunction
endclass

class timer_current_reg extends uvm_reg;
  `uvm_object_utils(timer_current_reg)
  uvm_reg_field current;
  function new(string name = "timer_current_reg");
    super.new(name, 32, UVM_NO_COVERAGE);
  endfunction
  virtual function void build();
    current = uvm_reg_field::type_id::create("current");
    current.configure(this, 32, 0, "RO", 1, 32'hffff_ffff, 1, 0, 0);
  endfunction
endclass

class timer_ctrl_reg extends uvm_reg;
  `uvm_object_utils(timer_ctrl_reg)
  rand uvm_reg_field en;
  rand uvm_reg_field mode;
  rand uvm_reg_field int_mask;
  function new(string name = "timer_ctrl_reg");
    super.new(name, 32, UVM_NO_COVERAGE);
  endfunction
  virtual function void build();
    en = uvm_reg_field::type_id::create("en");
    en.configure(this, 1, 0, "RW", 0, 1'b0, 1, 1, 0);
    mode = uvm_reg_field::type_id::create("mode");
    mode.configure(this, 1, 1, "RW", 0, 1'b0, 1, 1, 0);
    int_mask = uvm_reg_field::type_id::create("int_mask");
    int_mask.configure(this, 1, 2, "RW", 0, 1'b0, 1, 1, 0);
  endfunction
endclass

class timer_clear_reg extends uvm_reg;
  `uvm_object_utils(timer_clear_reg)
  uvm_reg_field zero;
  function new(string name = "timer_clear_reg");
    super.new(name, 32, UVM_NO_COVERAGE);
  endfunction
  virtual function void build();
    zero = uvm_reg_field::type_id::create("zero");
    zero.configure(this, 32, 0, "RO", 1, 32'h0, 1, 0, 0);
  endfunction
endclass

class timer_status_reg extends uvm_reg;
  `uvm_object_utils(timer_status_reg)
  uvm_reg_field int_status;
  function new(string name = "timer_status_reg");
    super.new(name, 32, UVM_NO_COVERAGE);
  endfunction
  virtual function void build();
    int_status = uvm_reg_field::type_id::create("int_status");
    int_status.configure(this, 1, 0, "RO", 1, 1'b0, 1, 0, 0);
  endfunction
endclass

class timer_raw_global_reg extends uvm_reg;
  `uvm_object_utils(timer_raw_global_reg)
  uvm_reg_field raw;
  function new(string name = "timer_raw_global_reg");
    super.new(name, 32, UVM_NO_COVERAGE);
  endfunction
  virtual function void build();
    raw = uvm_reg_field::type_id::create("raw");
    raw.configure(this, 4, 0, "RO", 1, 4'h0, 1, 0, 0);
  endfunction
endclass

class timer_summary_reg extends uvm_reg;
  `uvm_object_utils(timer_summary_reg)
  uvm_reg_field summary;
  function new(string name = "timer_summary_reg");
    super.new(name, 32, UVM_NO_COVERAGE);
  endfunction
  virtual function void build();
    summary = uvm_reg_field::type_id::create("summary");
    summary.configure(this, 4, 0, "RO", 1, 4'h0, 1, 0, 0);
  endfunction
endclass

class timer_clr_all_reg extends uvm_reg;
  `uvm_object_utils(timer_clr_all_reg)
  uvm_reg_field zero;
  function new(string name = "timer_clr_all_reg");
    super.new(name, 32, UVM_NO_COVERAGE);
  endfunction
  virtual function void build();
    zero = uvm_reg_field::type_id::create("zero");
    zero.configure(this, 32, 0, "RO", 1, 32'h0, 1, 0, 0);
  endfunction
endclass

class timer_reg_block extends uvm_reg_block;
  `uvm_object_utils(timer_reg_block)

  timer_load_reg       t1_load, t2_load, t3_load, t4_load;
  timer_current_reg    t1_cur,  t2_cur,  t3_cur,  t4_cur;
  timer_ctrl_reg       t1_ctrl, t2_ctrl, t3_ctrl, t4_ctrl;
  timer_clear_reg      t1_clear, t2_clear, t3_clear, t4_clear;
  timer_status_reg     t1_status, t2_status, t3_status, t4_status;
  timer_summary_reg    int_summary;
  timer_clr_all_reg    clr_all;
  timer_raw_global_reg raw_all;

  function new(string name = "timer_reg_block");
    super.new(name, UVM_NO_COVERAGE);
  endfunction

  local function void add_channel(int ch, bit [39:0] base, string tag,
                                  output timer_load_reg lreg,
                                  output timer_current_reg creg,
                                  output timer_ctrl_reg xreg,
                                  output timer_clear_reg kreg,
                                  output timer_status_reg sreg);
    lreg = timer_load_reg::type_id::create({"t", tag, "_load"});
    lreg.configure(this, null, ""); lreg.build();
    default_map.add_reg(lreg, base + 40'h00, "RW");
    creg = timer_current_reg::type_id::create({"t", tag, "_cur"});
    creg.configure(this, null, ""); creg.build();
    default_map.add_reg(creg, base + 40'h04, "RO");
    xreg = timer_ctrl_reg::type_id::create({"t", tag, "_ctrl"});
    xreg.configure(this, null, ""); xreg.build();
    default_map.add_reg(xreg, base + 40'h08, "RW");
    kreg = timer_clear_reg::type_id::create({"t", tag, "_clear"});
    kreg.configure(this, null, ""); kreg.build();
    default_map.add_reg(kreg, base + 40'h0c, "RO");
    sreg = timer_status_reg::type_id::create({"t", tag, "_status"});
    sreg.configure(this, null, ""); sreg.build();
    default_map.add_reg(sreg, base + 40'h10, "RO");
  endfunction

  virtual function void build();
    default_map = create_map("default_map", 0, 4, UVM_LITTLE_ENDIAN);
    default_map.set_auto_predict(0);

    add_channel(0, SOC_TIMER_BASE + 40'h00, "1", t1_load, t1_cur, t1_ctrl, t1_clear, t1_status);
    add_channel(1, SOC_TIMER_BASE + 40'h14, "2", t2_load, t2_cur, t2_ctrl, t2_clear, t2_status);
    add_channel(2, SOC_TIMER_BASE + 40'h28, "3", t3_load, t3_cur, t3_ctrl, t3_clear, t3_status);
    add_channel(3, SOC_TIMER_BASE + 40'h3c, "4", t4_load, t4_cur, t4_ctrl, t4_clear, t4_status);

    int_summary = timer_summary_reg::type_id::create("int_summary");
    int_summary.configure(this, null, ""); int_summary.build();
    default_map.add_reg(int_summary, SOC_TIMER_BASE + 40'hA0, "RO");
    clr_all = timer_clr_all_reg::type_id::create("clr_all");
    clr_all.configure(this, null, ""); clr_all.build();
    default_map.add_reg(clr_all, SOC_TIMER_BASE + 40'hA4, "RO");
    raw_all = timer_raw_global_reg::type_id::create("raw_all");
    raw_all.configure(this, null, ""); raw_all.build();
    default_map.add_reg(raw_all, SOC_TIMER_BASE + 40'hA8, "RO");

    lock_model();
  endfunction
endclass
