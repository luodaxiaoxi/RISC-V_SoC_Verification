// ============================================================================
// APB protocol functional coverage (EV-11)
//   - all 4 timer channels: load/current/ctrl/clear/status
//   - global summary (0xa0), clear-all (0xa4), raw status (0xa8)
//   - non_timer observation: this passive APB monitor is wired to the timer
//     slot PS2 only; other APB slots are outside the probe scope. The
//     out-of-scope bin is explicitly ignored with this documented rationale
//     (not a silent unreachable requirement).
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
      bins timer = {1'b1};
      ignore_bins non_timer_out_of_scope = {1'b0};
    }
    cp_timer_reg: coverpoint offset iff (is_timer) {
      bins t1_load   = {40'h00};
      bins t1_cur    = {40'h04};
      bins t1_ctrl   = {40'h08};
      bins t1_clear  = {40'h0c};
      bins t1_status = {40'h10};
      bins t2_load   = {40'h14};
      bins t2_cur    = {40'h18};
      bins t2_ctrl   = {40'h1c};
      bins t2_clear  = {40'h20};
      bins t2_status = {40'h24};
      bins t3_load   = {40'h28};
      bins t3_cur    = {40'h2c};
      bins t3_ctrl   = {40'h30};
      bins t3_clear  = {40'h34};
      bins t3_status = {40'h38};
      bins t4_load   = {40'h3c};
      bins t4_cur    = {40'h40};
      bins t4_ctrl   = {40'h44};
      bins t4_clear  = {40'h48};
      bins t4_status = {40'h4c};
      bins summary   = {40'ha0};
      bins clr_all   = {40'ha4};
      bins raw_all   = {40'ha8};
    }
    cp_channel: coverpoint offset iff (is_timer) {
      bins ch1      = {[40'h00:40'h10]};
      bins ch2      = {[40'h14:40'h24]};
      bins ch3      = {[40'h28:40'h38]};
      bins ch4      = {[40'h3c:40'h4c]};
      bins global   = {40'ha0, 40'ha4, 40'ha8};
    }
    cx_dir_reg: cross cp_write, cp_timer_reg;
    cx_dir_channel: cross cp_write, cp_channel;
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
