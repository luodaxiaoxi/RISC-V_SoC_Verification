# Coverage Closure Summary (EV-11/EV-14)

## Current Evidence (2026-12-31, COV=1)

| Metric | Value |
|---|---|
| Build | COV=1 VCS build `9a22bf68d908a2adf5bc3e29b6b3f2946d8428cc4737e2fae0760aae3fe9fb29` |
| Merged eligible runs | 14 (`coverage_merge_manifest.json`: 4 IP benches, soc_smoke, 6 soc_directed, 3 nightly_random seeds 1/2/3) |
| Excluded runs | 7 `env_selftest`/framework runs (coverage_eligible=false; not DUT pass coverage) |
| Total functional GROUP score | **94.05%** (`axi_cov.cg_axi` 70.88, `cg_fw` 87.50, `cg_plic` 100, `cg_apb` 100, `cg_reset` 100, `cg_irq` 100, `cg_bus` 100) |
| Assertion coverage score | **59.21%** — DUT/non-alt assertions 58: 44 active (real successes>0, failures=0), 14 vacuous, 0 failed, 0 no-attempt; alt selftest-only 18 tracked separately |
| Report paths | `05_Verification/05_Coverage/coverage_report/` (`dashboard.html`, `dashboard.txt`, `groups.txt`, `asserts.txt`), `assertion_activation.md`, `coverage_merge_manifest.json` |
| Traceability | `05_Verification/05_Coverage/requirements_traceability.md` |
| Historical baseline (do not reuse as current acceptance) | 8-test single-seed baseline at review commit `935d449`, old group 63.64% (`07_Test_Report/Regression_Report_soc.md`/`Smoke_Test_Report.md` retained with commit/scope note) |

## Open Coverage Holes / Tracking (not silently deleted)

| Hole / item | Classification | Reason / evidence | Closure action / owner |
|---|---|---|---|
| `cg_axi.cp_resp.exokay`, `.decerr` | Waived coverage scope (W-103) | `axi_err128` returns SLVERR only; legal slaves return OKAY; bins retained | Waiver W-103; re-open if response policy changes |
| `cg_axi.cp_burst.fixed`, `cp_len.len_4_15/len_16_255`, `cx_dir_burst/cx_burst_size` | Open coverage | Current CPU/active benches use INCR / len 0..1; fixed & long bursts not generated | Add active AXI bench FIXED/WRAP/long-burst cases after IP-001 slave contract confirmation; do not delete bins |
| `cg_axi.cp_aw_w_order` W-before-AW, `cp_aw_w_gap` short/long, `cp_stall` (uncovered subset), `cp_wstrb.zero`, partial `cx_wr_lane_strobe` | Open coverage | Legal traffic currently AW-first with full/selected strobes and limited stall extents; active driver has no W-before-AW/wait-state stall injection | Extend active IP bench/sequence with controlled W-before-AW/backpressure/partial-strobe cases; keep bins documented |
| `cg_axi.cp_boundary` uncovered subset | Open coverage | Start/end boundary hit (page start/end in SRAM bench), crossing intentionally not legal | Keep crossing bin as protocol negative/expected-error tracking; no legal crossing stimulus by contract |
| `cg_fw.cp_fw_result.fail` | Policy scope | Only firmware FAIL-path test (`soc_fw_fail_test`) runs in excluded `env_selftest`; failed/pass DUT coverage excludes selftests | Covered separately by `soc_fw_fail_test`; not counted as DUT pass coverage |
| AXI stability SVA `a_ar/aw/w/r/b_stable` (14 vacuous DUT assertions: `u_axi_sva`, `u_ip_axi_sva`, `u_ip_rom_axi_sva`) | Open SVA activation | Current legal DUT/IP-bench traffic never has VALID&&!READY stall on those channels; `soc_protocol_selftest` exercises stall stability on alternate VIFs (legal stall + injected change detected by AXI_SVA, expected report count checked) | Add backpressure/stall stimulus to active AXI bench or dedicated DUT stall test; record `asserts.txt` real successes >0; do not declare closure from 0 failures alone |
| External RTL dependency: full SIZE/BURST/INCR, SRAM 32MB window/alias | Open/BLOCKED IP cases | See `08_Analysis_and_Signoff/07_Bug_Closure/ip_cases.md` IP-001/IP-002 | Keep FAIL/BLOCKED until RTL/spec evidence; checkers not relaxed |

## Closure Criteria (current scope)

1. All implemented directed/selftest/IP/nightly required cases execute and PASS; DMA/power remain
   NOT_IMPLEMENTED/out-of-scope separately (W-101).
2. Every requirement in `requirements_traceability.md` has stimulus + checker + coverage/assertion
   evidence; legal traffic zero false errors; specified fault injection detected by expected report IDs.
3. Any uncovered bin/assertion is listed above with reason and concrete closure action/waiver, owner,
   baseline and invalidation condition; no blanket 100% requirement for out-of-scope C910 features.
4. Coverage merges only compatible PASS eligible runs with recorded run IDs; framework/failed runs excluded.
5. SVA evidence records attempts and real successes (not merely zero failures).
