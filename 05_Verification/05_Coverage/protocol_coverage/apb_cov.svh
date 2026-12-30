// ============================================================================
// APB protocol functional coverage
// ============================================================================
class apb_cov extends uvm_object;
  `uvm_object_utils(apb_cov)

  covergroup cg_apb with function sample(bit write, bit [39:0] offset, bit is_timer);
    option.per_instance = 1;
    cp_write: coverpoint write {
      bins rd = {1'b0};
      bins wr = {1'b1};
    }
    cp_is_timer: coverpoint is_timer {
      bins timer    = {1'b1};
      bins non_timer = {1'b0};
    }
    cp_timer_reg: coverpoint offset iff (is_timer) {
      bins t1_load   = {40'h00};
      bins t1_cur    = {40'h04};
      bins t1_ctrl   = {40'h08};
      bins t1_clear  = {40'h0c};
      bins t1_status = {40'h10};
      bins t2_load   = {40'h14};
      bins t2_ctrl   = {40'h1c};
      bins t3_load   = {40'h28};
      bins t3_ctrl   = {40'h30};
      bins t4_load   = {40'h3c};
      bins t4_ctrl   = {40'h44};
      bins raw_all   = {40'ha8};
      bins clr_all   = {40'ha4};
    }
    cx_dir_reg: cross cp_write, cp_timer_reg;
  endgroup

  function new(string name = "apb_cov");
    super.new(name);
    cg_apb = new();
  endfunction

  function void sample_item(apb_item tr);
    bit is_timer = (tr.addr >= SOC_TIMER_BASE && tr.addr <= SOC_TIMER_END);
    bit [39:0] off = is_timer ? (tr.addr - SOC_TIMER_BASE) : 40'h0;
    cg_apb.sample(tr.write, off, is_timer);
  endfunction
endclass
