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
  int unsigned plic_claim_cnt[4];
  int unsigned plic_complete_cnt[4];

  int unsigned pending_axi_txns;
  int unsigned pending_apb_txns;
  int unsigned epoch;
  int unsigned reset_events;

  bit          fw_done;
  bit          fw_pass;
  bit          fw_fail;
  int unsigned fw_test_id;
  int unsigned fw_epoch;
  int unsigned fw_status_code;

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
    foreach (plic_claim_cnt[i]) plic_claim_cnt[i] = 0;
    foreach (plic_complete_cnt[i]) plic_complete_cnt[i] = 0;
    xintc_events = 0; plic_me_cnt = 0;
    pending_axi_txns = 0; pending_apb_txns = 0;
    epoch = 0; reset_events = 0;
    fw_done = 0; fw_pass = 0; fw_fail = 0;
    fw_test_id = 0; fw_epoch = 0; fw_status_code = 0;
  endfunction

  function void mark_fw_done(bit pass);
    fw_done = 1;
    fw_pass = pass;
    fw_fail = !pass;
    -> fw_done_ev;
  endfunction

  function void clear_completion();
    fw_done = 0;
    fw_pass = 0;
    fw_fail = 0;
    fw_test_id = 0;
    fw_epoch = 0;
    fw_status_code = 0;
  endfunction

  function void mark_fw_completion(int unsigned test_id, int unsigned epoch, bit pass);
    fw_done = 1;
    fw_pass = pass;
    fw_fail = !pass;
    fw_test_id = test_id;
    fw_epoch = epoch;
    fw_status_code = pass ? 8'h5A : 8'hA5;
    -> fw_done_ev;
  endfunction

  function void notify_irq();
    -> irq_ev;
  endfunction
endclass
