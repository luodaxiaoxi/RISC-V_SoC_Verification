# Bug / Issue Closure List (EV-14)

| ID | Date | Summary | Root cause | Fix / Evidence | Status |
|---|---|---|---|---|---|
| BUG-001 | 2026-12-30 | AXI monitor saw "R beat without pending AR" and assertion "AR payload changed while waiting for arready" | `tb_top.sv` probed `dut.pad_biu_arready` (interconnect output) instead of `dut.fifo_biu_arready` (CPU-side handshake through `axi_fifo`) | Changed probe to `dut.fifo_biu_arready` in `tb_top.sv`; smoke/bus/memory/reset runs PASS | CLOSED |
| BUG-002 | 2026-12-30 | AXI SVA `wlast |-> wvalid` failed 1168 cycles | Assertion was stricter than AXI spec; master may leave WLAST high while WVALID low (only meaningful when WVALID) | Removed overly strict assertion; `soc_protocol_selftest` positive/negative matrix PASS | CLOSED |
| BUG-003 | 2026-12-31 | Issue #1: Regression could report PASS on missing/empty/stale logs, ignored simulator exit code, or used multiple summaries | `parse_logs.py`/runner did not require final summary/markers/exit code/fresh log; stale logs could be reused | Commit `3f02c34`: shared result protocol (`run_result.py`), fresh logs, final summary/markers, exit-code/timeout reasons, unique runs; fixtures in `tooling_selftest.py` (parser + run_result cases PASS) | CLOSED (reverified EV-12) |
| BUG-004 | 2026-12-31 | Issue #2 EV-05/06: WB magic completion could misclassify ordinary data and did not distinguish stale/duplicate/wrong-test completion; fixed-delay finish | Completion relied on internal WB data magic; no test_id/epoch handshake | Added PS3 mailbox (`soc_mailbox.v`, `0x1001_6000`), `soc_status_monitor` validation, firmware scenarios 0..7, FAIL path; evidence `soc_completion_selftest`, `soc_fw_fail_test`, smoke/reset (`STATUS_MON Completion accepted ... epoch=2`) | CLOSED |
| BUG-005 | 2026-12-31 | Issue #2 EV-07: SRAM check only used activity counts; firmware cache-hit self-check did not prove SRAM write path | Write-back cache absorbed stores; no byte-level model | Added `soc_memory_model` (valid mask/WSTRB/lane/burst/pat), ERR SLVERR policy, scenario 1 uncached SRAM writes; evidence `soc_memory_selftest` + `soc_memory_test` + SRAM active bench (partial/narrow/page boundary) | CLOSED |
| BUG-006 | 2026-12-31 | Issue #2 EV-07: Firmware scenario 4 expected synchronous load-fault with `mepc+4`, but C910 delivers AXI SLVERR as asynchronous load bus-error exception | C910 BIU maps SLVERR to async exception with retire PC, so `mepc+4` could return to wrong PC | Handler resumes at `recovery_pc` label set before fault; scenario 4 PASS, scoreboard checks SLVERR (`soc_error_response_test`); wrong OKAY would FAIL via `expect_err_slverr` | CLOSED |
| BUG-007 | 2026-12-31 | Issue #2 EV-08: Timer RAL reset/fields/volatile inaccurate and no dynamic model; Timer bench only channel 1 | RTL/reset details not captured in RAL; static shadow only | Accurate `timer_reg_block`, `soc_timer_oracle`, `soc_timer_oracle_selftest`, expanded Timer APB bench; evidence timer bench + oracle selftest PASS | CLOSED |
| BUG-008 | 2026-12-31 | Issue #2 EV-09: Unconditional fixed-window timer_irq[0]->PLIC SVA could false-fail with threshold/enable masking; bridge conversion unchecked | PLIC delivery depends on runtime configuration; no AXI↔APB correlation | Removed fixed-window SVA; PLIC context probes + config-aware `irq_monitor`; scenario 6 `soc_plic_sources_test`; `soc_bridge_checker` in env+bench + `soc_bridge_selftest`; evidence all PASS | CLOSED |
| BUG-009 | 2026-12-31 | Issue #2 EV-09: Handler prologue with function call saved uninitialized FP regs to stack causing X WDATA/XSTRB/mispairing under interrupts | Compiler saved FP regs when a call existed in interrupt handler; FP state uninitialized in this TB | Removed call from `plic_timer_irq_handler` (only integer saves); scenario 6 `soc_plic_sources_test` PASS, `BRG_SUMMARY matched=56 mismatches=0`, no AXI_MON_XZ | CLOSED |
| OBS-001 | 2026-12-30 | `expect_sram_access` failed because AXI `sram_wr=0` with write-back cache | C910 write-back cache absorbed firmware stores; old check only counted read activity | EV-07 closure: firmware scenario 1 disables D-cache around SRAM R/W, real AXI SRAM writes observed (`sram_wr=4` in reset/smoke evidence), byte model checks data; old read-only relaxation removed | CLOSED (EV-07) |

## IP / external RTL dependency cases

Tracked separately in [`ip_cases.md`](ip_cases.md). Open/BLOCKED IP cases are not waived by
relaxing checkers.

## Template for new bugs

| ID | Date | Summary | Root cause | Fix / Evidence | Status |
|---|---|---|---|---|---|
| BUG-xxx | | | | | OPEN/CLOSED |
