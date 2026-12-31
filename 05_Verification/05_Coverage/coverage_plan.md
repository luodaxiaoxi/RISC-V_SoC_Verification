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
| `cg_irq` | kind (timer/xintc/plic/claim/complete), timer_idx (0..3) | Interrupt path coverage |
| `cg_plic` (EV-09) | source 18..21 × timer/PLIC/claim/complete, pending/enable/active, priority>threshold | PLIC config-aware coverage |

## 3. Goals

| Metric | Phase 1 Target | Notes |
|---|---|---|
| Directed test scenarios | 100% of planned directed tests implemented | 7 functional directed tests (smoke/bus/memory/interrupt/plic_sources/reset/error) + 3 placeholders; 7 env/selftest + 4 IP bench |
| Functional covergroup score | Tracked in coverage report | Model updated for error region/4 timers/PLIC; rerun COV=1 regression to refresh coverage_report (old 63.64% reflected prior 8-test baseline) |
| Protocol assertions | 0 failures in regression | Achieved |
| Code coverage | Optional — enable with `COV=1`; target set after first full run | Not required for Phase 1 |

## 4. Current Results

- Latest functional/code coverage report: regenerate with `COV=1` after EV-06..09
  (new tests/scenarios: ERR region, timer channels 2..4 + all registers/global,
  PLIC sources 18..21 threshold/enable/pending/claim/complete, memory model,
  bridge correlation). The checked-in `coverage_report/` may predate these tests;
  do not cite the old 63.64% (8-test baseline) as current closure evidence.
- Current functional covergroups include protocol `axi_cov`/`apb_cov`/`cross_cov`
  and scenario `cg_fw`/`cg_irq`/`cg_plic`. Environment/checker selftests and
  IP benches are separate evidence and not merged as SoC functional coverage.

### Remaining closure areas

| Uncovered / refinement area | Reason | Closure action |
|---|---|---|
| AXI `cp_burst = fixed/wrap` | CPU cache-line fills / firmware use INCR subset | Active AXI IP bench or targeted master sequences; kernel-level behavior documented |
| `cp_len` large (16-255) | minimal firmware short bursts | Long burst test or active master sequences |
| Code coverage holes | COV=1 report needs refresh after new tests | Run COV=1 regression + urg and record run IDs |
| SVA activation evidence | counts not yet recorded per assertion | EV-11 |

## 5. Coverage Collection Flow

```bash
COV=1 ./06_Tools_and_Scripts/compile/compile.sh      # enable code coverage
python3 06_Tools_and_Scripts/regression/regress.py --suite soc --seeds 1
./06_Tools_and_Scripts/coverage/gen_coverage_report.sh
# HTML report: 05_Verification/05_Coverage/coverage_report/dashboard.html
```
