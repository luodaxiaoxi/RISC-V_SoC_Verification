# Coverage Plan — Minimal C910 SoC

## 1. Coverage Types

| Type | Tool / Implementation | Location |
|---|---|---|
| Functional (covergroup) | SystemVerilog covergroups in `soc_coverage_collector` | `05_Coverage/*/` |
| Protocol (covergroup) | AXI/APB covergroups sampled from monitors | `protocol_coverage/` |
| Cross (covergroup) | Bus × direction × region cross | `cross_coverage/` |
| Assertion coverage | SVA assertion attempts/success (VCS `-cm assert`) | `04_Assertion/` |
| Code coverage (optional) | VCS `-cm line+cond+fsm+tgl+branch` (`COV=1`) | `compile.sh` |

## 2. Covergroups

### 2.1 `axi_cov::cg_axi` (protocol_coverage/axi_cov.svh)

| Coverpoint | Bins | Purpose |
|---|---|---|
| `cp_dir` | rd, wr | AXI read/write coverage |
| `cp_region` | rom, sram, apb, err | Address map decode coverage |
| `cp_burst` | fixed, incr, wrap | AXI burst type coverage |
| `cp_size` | b1,b2,b4,b8,b16 | AXI transfer size coverage |
| `cp_len` | single (0), 1-3, 4-15, 16-255 | Burst length coverage |
| `cp_resp` | okay, err | Response type coverage |
| crosses | dir×region, dir×burst, burst×size | Interaction coverage |

### 2.2 `apb_cov::cg_apb` (protocol_coverage/apb_cov.svh)

| Coverpoint | Bins | Purpose |
|---|---|---|
| `cp_write` | rd, wr | APB direction |
| `cp_is_timer` | timer, non_timer | APB address space coverage |
| `cp_timer_reg` | t1_load/cur/ctrl/clear/status, t2..t4 load/ctrl, raw_all, clr_all | Timer register coverage |
| `cx_dir_reg` | cross write × timer_reg | Read/write per register |

### 2.3 `cross_cov::cg_bus` (cross_coverage/cross_cov.svh)

| Coverpoint | Bins | Purpose |
|---|---|---|
| `cp_bus` | axi, apb | Bus type |
| `cp_write` | rd, wr | Direction |
| `cp_region` | rom, sram, apb, err | Region |
| `cx_bus_region` | cross (apb×non-apb ignored) | Bus/region legal combination |
| `cx_bus_dir` | cross | Bus × direction |

### 2.4 `soc_func_cov` (functional_coverage/soc_func_cov.svh)

| Covergroup | Coverpoints | Purpose |
|---|---|---|
| `cg_fw` | fw_pass (pass/fail), timer_irqs (0/1/many), apb_timer_ops (0/1-5/6+), plic_seen | Scenario-level closure |
| `cg_irq` | kind (timer/xintc/plic), timer_idx (0..3) | Interrupt path coverage |

## 3. Goals

| Metric | Phase 1 Target | Notes |
|---|---|---|
| Directed test scenarios | 100% of planned directed tests implemented | 8 test classes exist (5 functional + 3 placeholders) |
| Functional covergroup score | ≥ 60% in first bring-up (63.64% achieved) | Remaining bins require new firmware scenarios (error region, fixed/wrap bursts, timer 2-4, etc.) |
| Protocol assertions | 0 failures in regression | Achieved |
| Code coverage | Optional — enable with `COV=1`; target set after first full run | Not required for Phase 1 |

## 4. Current Results (single seed, 8 tests)

- Functional coverage: **63.64%** (`Number of tests: 8`, merged in `simv_uvm.vdb`).
- Report: `05_Coverage/coverage_report/dashboard.html` (`summary.txt`).

### Known uncovered bins / closure plan

| Uncovered area | Reason | Closure action |
|---|---|---|
| AXI `cp_region = err` | Firmware never accesses error region | Add negative test firmware accessing `0x2000_0000` (expects AXI error) |
| AXI `cp_burst = fixed/wrap` | CPU cache-line fills use INCR only | Add firmware performing unaligned/instruction accesses that trigger WRAP, or active AXI master |
| `cp_len` large (16-255) | minimal firmware short bursts | Add long burst test via cache line fills / active master |
| APB t2/t3/t4 registers | firmware uses timer1 only | Extend firmware to exercise 4 timers |
| `cp_write = rd` on clear/raw | firmware only writes load/ctrl | Add reads of all timer registers |
| `cp_region = other` | illegal mappings | Not applicable/no such region reachable |

## 5. Coverage Collection Flow

```bash
COV=1 ./06_Tools_and_Scripts/compile/compile.sh      # enable code coverage
python3 06_Tools_and_Scripts/regression/regress.py --suite soc --seeds 1
./06_Tools_and_Scripts/coverage/gen_coverage_report.sh
# HTML report: 05_Verification/05_Coverage/coverage_report/dashboard.html
```
