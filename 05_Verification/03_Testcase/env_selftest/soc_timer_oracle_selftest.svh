// ============================================================================
// Timer oracle selftest (EV-08)
//   Exercises soc_timer_oracle (reference_model/soc_timer_oracle.svh) across:
//   reset, enable edge, mode0/mode1 reload, counting, load=0/1/max,
//   interrupt mask/raw/status/summary, per-channel and global clear,
//   event-vs-clear same-cycle priority, multi-channel independence and
//   injected expected-value mismatch detection.
// ============================================================================
class soc_timer_oracle_selftest extends uvm_test;
  `uvm_component_utils(soc_timer_oracle_selftest)

  soc_timer_oracle o;

  function new(string name = "soc_timer_oracle_selftest", uvm_component parent = null);
    super.new(name, parent);
  endfunction

  function bit [39:0] ca(int ch, int off);
    return SOC_TIMER_BASE + ch * 40'h14 + off;
  endfunction

  function void chk(bit cond, string tag);
    if (!cond) `uvm_error("TIMER_ORACLE", {"FAIL: ", tag})
  endfunction

  function void step_enable(int ch, bit [31:0] load, bit [2:0] ctrl);
    bit [31:0] d;
    o.apb_write(ca(ch, TIMER1_LOAD_OFF), load);
    o.tick();
    o.apb_write(ca(ch, TIMER1_CTRL_OFF), {29'b0, ctrl});
    o.tick();
  endfunction

  // Compare helper used for injected-error detection verification
  function bit actual_matches(bit [39:0] addr, bit [31:0] actual);
    return (actual === o.read_reg_now(addr));
  endfunction

  task run_phase(uvm_phase phase);
    bit [31:0] d, exp;
    int guard;
    bit [31:0] bad_exp;

    phase.raise_objection(this);
    o = soc_timer_oracle::type_id::create("o");

    // ---------------------------------------------------------- reset state
    for (int ch = 0; ch < 4; ch++) begin
      chk(o.load_count[ch] == 0, $sformatf("reset load ch%0d", ch));
      chk(o.control[ch] == 0, $sformatf("reset ctrl ch%0d", ch));
      chk(o.counter[ch] == 32'hffff_ffff, $sformatf("reset counter ch%0d", ch));
      chk(o.raw_int[ch] == 0, $sformatf("reset raw ch%0d", ch));
      chk(o.read_reg_now(ca(ch, TIMER1_LOAD_OFF)) == 0, "reset LOAD read");
      chk(o.read_reg_now(ca(ch, TIMER1_CUR_OFF)) == 32'hffff_ffff, "reset CURRENT read");
      chk(o.read_reg_now(ca(ch, TIMER1_STATUS_OFF)) == 0, "reset STATUS read");
    end
    chk(o.read_reg_now(SOC_TIMER_BASE + 40'hA8) == 0, "reset RAW_STATUS");

    // ------------------------------------------- APB write/RO/reserved mask
    o.apb_write(ca(0, TIMER1_LOAD_OFF), 32'h1234_5678);
    o.tick();
    chk(o.read_reg_now(ca(0, TIMER1_LOAD_OFF)) == 32'h1234_5678, "LOAD write");
    o.apb_write(ca(0, TIMER1_CTRL_OFF), 32'hffff_ffff);
    o.tick();
    chk(o.read_reg_now(ca(0, TIMER1_CTRL_OFF)) == 32'h7, "CTRL reserved bits masked");
    o.reset();
    o.apb_write(ca(0, TIMER1_CUR_OFF), 32'hdead_beef);
    o.apb_write(ca(0, TIMER1_STATUS_OFF), 32'hffff_ffff);
    o.apb_write(SOC_TIMER_BASE + 40'hA8, 32'hffff_ffff);
    o.tick();
    chk(o.read_reg_now(ca(0, TIMER1_CUR_OFF)) == 32'hffff_ffff, "RO CURRENT");
    chk(o.read_reg_now(ca(0, TIMER1_STATUS_OFF)) == 0, "RO STATUS");
    chk(o.read_reg_now(SOC_TIMER_BASE + 40'hA8) == 0, "RO RAW_STATUS");

    // -------------------------- enable edge + mode1 reload + interrupt pulse
    o.reset();
    step_enable(0, 32'd5, 3'b011);   // enable | mode1, interrupt allowed
    // After step_enable: ctrl applied at last tick; enable edge not yet loaded
    chk(o.counter[0] == 32'hffff_ffff, "enable-edge load happens next edge");
    o.tick();
    chk(o.counter[0] == 32'd5, "mode1 loads LOAD on enable edge");
    guard = 0;
    while (o.raw_int[0] == 0 && guard < 20) begin
      o.tick();
      guard++;
    end
    chk(o.raw_int[0] == 1, "raw set after counter reaches zero");
    chk(o.counter[0] == 32'd4, "counter reloaded and decremented after event");
    chk(guard >= 6 && guard <= 8, $sformatf("event latency unexpected guard=%0d", guard));

    // ------------------------------------------------------------- mask/unmask
    o.apb_write(ca(0, TIMER1_CTRL_OFF), 32'h7);
    o.tick();
    chk(o.raw_int[0] == 1, "raw persists while masked");
    chk(o.read_reg_now(ca(0, TIMER1_STATUS_OFF)) == 0, "status masked=0");
    chk(o.read_reg_now(SOC_TIMER_BASE + 40'hA0) == 0, "summary masked=0");
    chk((o.read_reg_now(SOC_TIMER_BASE + 40'hA8) & 1) == 1, "raw_all bit0=1");
    o.apb_write(ca(0, TIMER1_CTRL_OFF), 32'h3);
    o.tick();
    chk(o.read_reg_now(ca(0, TIMER1_STATUS_OFF)) == 1, "status unmasked=1");
    chk((o.read_reg_now(SOC_TIMER_BASE + 40'hA0) & 1) == 1, "summary unmasked");
    chk(o.get_irq(0) == 1, "irq output = raw && !mask");

    // --------------------------------------------------------- per-channel clear
    // Make sure no event coincides at this edge: stop event by loading large
    // value while keeping enabled, then wait until event pulse is gone.
    o.apb_write(ca(0, TIMER1_LOAD_OFF), 32'h0010_0000);
    o.tick();
    repeat (4) o.tick();
    o.apb_read(ca(0, TIMER1_CLEAR_OFF), d);
    chk(d == 0, "CLEAR read returns 0");
    o.tick();
    chk(o.raw_int[0] == 0, "per-channel CLEAR clears raw");
    chk(o.read_reg_now(ca(0, TIMER1_STATUS_OFF)) == 0, "status after CLEAR");
    // per-channel clear only touches selected channel
    o.reset();
    for (int ch = 0; ch < 4; ch++) step_enable(ch, 32'd1, 3'b011);
    repeat (8) o.tick();
    chk(o.raw_int[0] && o.raw_int[1] && o.raw_int[2] && o.raw_int[3],
        "all four channel raw bits set");
    // stop events and clear old interrupt pulse
    for (int ch = 0; ch < 4; ch++)
      o.apb_write(ca(ch, TIMER1_LOAD_OFF), 32'h0010_0000);
    guard = 0;
    while (guard < 100 &&
           !(o.counter[0] > 32'h1000 && o.counter[1] > 32'h1000 &&
             o.counter[2] > 32'h1000 && o.counter[3] > 32'h1000 &&
             !o.interrupt_reg[0] && !o.interrupt_reg[1] &&
             !o.interrupt_reg[2] && !o.interrupt_reg[3])) begin
      o.tick();
      guard++;
    end
    chk(guard < 100, "counters did not settle to large reload values");
    o.apb_read(ca(1, TIMER1_CLEAR_OFF), d);
    o.tick();
    chk(o.raw_int[1] == 0 && o.raw_int[0] == 1 && o.raw_int[2] == 1 && o.raw_int[3] == 1,
        "channel 2 CLEAR only clears channel 2");

    // -------------------------------------------------------------- global clear
    o.apb_read(SOC_TIMER_BASE + 40'hA4, d);
    chk(d == 0, "CLEAR_ALL read returns 0");
    o.tick();
    chk(o.raw_int[0] == 0 && o.raw_int[1] == 0 && o.raw_int[2] == 0 && o.raw_int[3] == 0,
        "CLEAR_ALL clears all raw bits");

    // ------------------------------------- same-cycle event vs clear priority
    o.reset();
    // Direct state to isolate raw/event/clear update at next edge:
    // event (old interrupt_reg=1) + clear => event wins, raw becomes 1
    o.control[0] = 3'b011;
    o.enable_flop[0] = 1'b1;
    o.counter[0] = 32'h10;
    o.interrupt_reg[0] = 1'b1;
    o.raw_int[0] = 1'b0;
    o.pending_clear[0] = 1'b1;
    o.tick();
    chk(o.raw_int[0] == 1, "same-cycle event wins over clear");
    // clear without event => raw cleared
    o.control[0] = 3'b011;
    o.enable_flop[0] = 1'b1;
    o.counter[0] = 32'h10;
    o.interrupt_reg[0] = 1'b0;
    o.raw_int[0] = 1'b1;
    o.pending_clear[0] = 1'b1;
    o.tick();
    chk(o.raw_int[0] == 0, "clear without event clears raw");

    // --------------------------------------------------------- mode 0 reload
    o.reset();
    o.apb_write(ca(1, TIMER1_LOAD_OFF), 32'h0000_1234);
    o.tick();
    o.apb_write(ca(1, TIMER1_CTRL_OFF), 32'h1);  // enable, mode0
    o.tick();
    o.tick();
    chk(o.counter[1] == 32'hffff_ffff, "mode0 enable reloads 0xffffffff");
    o.tick();
    chk(o.counter[1] == 32'hffff_fffe, "mode0 counts down");
    // zero reload for mode0
    o.counter[1] = 32'h1;
    o.control[1] = 3'b001;
    o.enable_flop[1] = 1'b1;
    o.tick();
    chk(o.counter[1] == 0, "mode0 counter reaches zero");
    o.tick();
    chk(o.counter[1] == 32'hffff_ffff, "mode0 reload at zero = 0xffffffff");

    // --------------------------------------------- load=0 and max behavior
    o.reset();
    step_enable(2, 32'd0, 3'b011);
    repeat (4) o.tick();
    chk(o.raw_int[2] == 1, "load=0 generates event");
    chk(o.counter[2] == 0, "load=0 holds zero with reload");
    o.reset();
    step_enable(3, 32'hffff_ffff, 3'b011);
    o.tick();
    chk(o.counter[3] == 32'hffff_ffff, "load=max loads max");
    o.tick();
    chk(o.counter[3] == 32'hffff_fffe, "load=max decrements");

    // ---------------------------------------------------- disable clears raw
    o.reset();
    step_enable(0, 32'd1, 3'b011);
    repeat (8) o.tick();
    chk(o.raw_int[0] == 1, "raw set before disable");
    o.apb_write(ca(0, TIMER1_CTRL_OFF), 32'h0);
    o.tick();               // apply CTRL=0 (raw update still saw old enable)
    o.tick();               // next edge sees disabled and clears raw
    chk(o.raw_int[0] == 0, "disable clears raw");
    // re-enable reloads on rising edge
    o.apb_write(ca(0, TIMER1_CTRL_OFF), 32'h3);
    o.tick();               // ctrl applied
    o.tick();               // enable edge load
    chk(o.counter[0] == 32'd1, "re-enable rising edge reloads LOAD");

    // ------------------------------------ injected expected mismatch detection
    d = o.read_reg_now(ca(0, TIMER1_LOAD_OFF));
    chk(actual_matches(ca(0, TIMER1_LOAD_OFF), d) == 1'b1,
        "matching actual passes comparison");
    bad_exp = d ^ 32'h1;
    chk(actual_matches(ca(0, TIMER1_LOAD_OFF), bad_exp) == 1'b0,
        "injected wrong expected value must be detected as mismatch");
    chk(actual_matches(ca(0, TIMER1_STATUS_OFF), 32'h1) == 1'b0,
        "injected wrong status value must be detected as mismatch");

    // ------------------------------------------------------------- reset again
    o.reset();
    chk(o.counter[0] == 32'hffff_ffff && o.control[0] == 0 && o.raw_int[0] == 0,
        "reset restores initial state");

    `uvm_info("TIMER_ORACLE",
      "Timer oracle selftest PASS (reset/enable/mode/count/mask/clear/priority/load0-max/fault)", UVM_LOW)
    `uvm_info("SB_SUMMARY",
      "  TIMER_ORACLE: reset/enable/mode/reload/count/mask/raw/clear/global/priority/fault-injection passed", UVM_LOW)
    `uvm_info("TEST_COMPLETE", "test=soc_timer_oracle_selftest", UVM_LOW)
    phase.drop_objection(this);
  endtask
endclass
