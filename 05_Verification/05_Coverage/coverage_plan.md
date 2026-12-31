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

## 4. Current Results (2026-12-31 COV=1 EV-11 baseline)

- **14 eligible runs merged** (`coverage_merge_manifest.json`): 4 IP benches, soc_smoke,
  6 soc_directed (bus/memory/interrupt/plic_sources/reset/error), 3 nightly_random seeds.
  7 env_selftest/framework runs excluded by `coverage_eligible=false`; every merged run has
  matching build_id/firmware_id/cov and isolated per-run testdata snapshot.
- Functional GROUP score **94.05%**: `cg_axi` 70.88, `cg_fw` 87.50, `cg_plic` 100,
  `cg_apb` 100, `cg_reset` 100, `cg_irq` 100, `cg_bus` 100.
- Assertion score **59.21%**; DUT assertions 58: 44 active, 14 vacuous (AXI stable-under-stall),
  0 failed, 0 without attempts; alt selftest-only 18 tracked separately. See `assertion_activation.md`.
- Traceability: `requirements_traceability.md`; open holes/closure actions:
  `08_Analysis_and_Signoff/05_Coverage_Closure/coverage_closure_summary.md`.
- Historical 8-test single-seed baseline 63.64% at commit `935d449` remains only as historical
  reference (see old test reports); it is not current acceptance evidence.
- Coverage merge is invoked by `./06_Tools_and_Scripts/coverage/gen_coverage_report.sh`; it builds
  the merged VDB from per-run snapshots, records run IDs/excluded reasons, extracts groups/asserts,
  and requires compatible PASS eligible runs.

### Remaining closure areas

Detailed per-bin/assertion tracking is maintained in
`08_Analysis_and_Signoff/05_Coverage_Closure/coverage_closure_summary.md` and
`requirements_traceability.md` (FIXED/long bursts, W-before-AW/gap, some stall/strobe crosses,
EXOKAY/DECERR waiver W-103, 14 vacuous AXI stable SVA, external IP-001/IP-002).

## 5. Coverage Collection Flow

```bash
COV=1 ./06_Tools_and_Scripts/compile/compile.sh      # enable code coverage
python3 06_Tools_and_Scripts/regression/regress.py --suite soc --seeds 1
./06_Tools_and_Scripts/coverage/gen_coverage_report.sh
# HTML report: 05_Verification/05_Coverage/coverage_report/dashboard.html
```
