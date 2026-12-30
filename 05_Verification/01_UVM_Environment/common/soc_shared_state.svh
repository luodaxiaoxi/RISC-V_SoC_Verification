// ============================================================================
// Shared verification state (counters / flags / events) between monitors,
// scoreboard, coverage and virtual sequences.
// ============================================================================
class soc_shared_state extends uvm_object;
  `uvm_object_utils(soc_shared_state)

  int unsigned axi_read_cnt;
  int unsigned axi_write_cnt;
  int unsigned axi_sram_read_cnt;
  int unsigned axi_sram_write_cnt;
  int unsigned axi_rom_read_cnt;
  int unsigned axi_apb_cnt;
  int unsigned axi_err_cnt;

  int unsigned apb_read_cnt;
  int unsigned apb_write_cnt;
  int unsigned apb_timer_ops;

  int unsigned timer_irq_cnt[4];
  int unsigned xintc_events;
  int unsigned plic_me_cnt;

  bit          fw_done;
  bit          fw_pass;
  bit          fw_fail;

  event        fw_done_ev;
  event        irq_ev;

  function new(string name = "soc_shared_state");
    super.new(name);
  endfunction

  function void reset();
    axi_read_cnt = 0; axi_write_cnt = 0;
    axi_sram_read_cnt = 0; axi_sram_write_cnt = 0;
    axi_rom_read_cnt = 0; axi_apb_cnt = 0; axi_err_cnt = 0;
    apb_read_cnt = 0; apb_write_cnt = 0; apb_timer_ops = 0;
    foreach (timer_irq_cnt[i]) timer_irq_cnt[i] = 0;
    xintc_events = 0; plic_me_cnt = 0;
    fw_done = 0; fw_pass = 0; fw_fail = 0;
  endfunction

  function void mark_fw_done(bit pass);
    fw_done = 1;
    fw_pass = pass;
    fw_fail = !pass;
    -> fw_done_ev;
  endfunction

  function void notify_irq();
    -> irq_ev;
  endfunction
endclass
