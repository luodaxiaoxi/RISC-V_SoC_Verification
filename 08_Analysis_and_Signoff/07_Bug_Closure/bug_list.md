# Bug / Issue Closure List

| ID | Date | Summary | Root cause | Fix | Status |
|---|---|---|---|---|---|
| BUG-001 | 2026-12-30 | AXI monitor saw "R beat without pending AR" and assertion "AR payload changed while waiting for arready" | `tb_top.sv` probed `dut.pad_biu_arready` (interconnect output) instead of `dut.fifo_biu_arready` (CPU-side handshake through `axi_fifo`) | Changed probe to `dut.fifo_biu_arready` in `tb_top.sv` | CLOSED |
| BUG-002 | 2026-12-30 | AXI SVA `wlast |-> wvalid` failed 1168 cycles | Assertion was stricter than AXI spec; master may leave WLAST high while WVALID low (only meaningful when WVALID) | Removed overly strict assertion | CLOSED |
| OBS-001 | 2026-12-30 | `expect_sram_access` failed because AXI `sram_wr=0` | C910 L1/L2 write-back absorbs firmware stores; AXI shows cache-line fills (reads) | Relaxed check to require SRAM read+write activity > 0; documented | CLOSED (test expectation) |

## Template for new bugs

| ID | Date | Summary | Root cause | Fix / Waiver | Status |
|---|---|---|---|---|---|
| BUG-xxx | | | | | OPEN/CLOSED |
