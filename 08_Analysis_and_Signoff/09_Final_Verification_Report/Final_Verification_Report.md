# Final Verification Report — Minimal C910 SoC (Current Scope Baseline)

## 1. Summary (2026-12-31)

| Item | Result |
|---|---|
| DUT | `04_RTL/soc_top/soc_top.v` (C910 Core0 + AXI ROM/SRAM + AXI→AHB→APB + 4-ch Timer + PS3 completion mailbox) |
| Environment | UVM 1.2 (`05_Verification/01_UVM_Environment/`), C firmware scenarios 0..7, passive SoC monitoring, standalone active IP benches |
| Simulator/build | VCS-MX O-2018.09-1; final COV=1 build `9a22bf68d908a2adf5bc3e29b6b3f2946d8428cc4737e2fae0760aae3fe9fb29` |
| Required layered suites | tooling_selftest 1/1, env_selftest 7/7, ip_directed 4/4, soc_smoke 1/1, soc_directed 6/6, nightly_random 3/3 — **all PASS** (UVM_ERROR/FATAL=0, SVA failures=0) |
| Not implemented (tracked separately) | `soc_dma_test`, `soc_power_test` marked `NOT_IMPLEMENTED` / out-of-scope; old stress placeholder replaced by real seeded scenario 7 nightly_random |
| Checker selftests | tooling fixtures 27/27 PASS; protocol positive/negative matrix PASS; completion/memory/timer-oracle/bridge selftests PASS; checker expected report IDs/counts verified without suppressing unexpected errors |
| Functional coverage | **GROUP 94.05%** across 14 eligible runs (`coverage_merge_manifest.json`); `cg_axi` 70.88, `cg_fw` 87.50, `cg_plic`/`cg_apb`/`cg_reset`/`cg_irq`/`cg_bus` 100% |
| SVA activation | DUT/non-alt 58 assertions: 44 active (real successes >0, failures=0), 14 vacuous (AXI stability stall assertions, open closure item), 0 failed, 0 without attempts; alt selftest-only 18 tracked separately (`assertion_activation.md`) |
| Traceability / closure | `05_Verification/05_Coverage/requirements_traceability.md`, `08_Analysis_and_Signoff/05_Coverage_Closure/coverage_closure_summary.md` |
| Signoff conclusion | **PASS for current minimal SoC scope with open tracked items/IP cases**; not a CPU ISA verification or chip signoff |

## 2. Contract / Architecture Implemented

- Protocol/requirements contract: `05_Verification/00_Verification_Plan/Verification_Requirements.md`,
  `Verification_Environment_Spec.md`, `Verification_Strategy.md`, `SoC_Testplan.md`.
- Completion: PS3 APB mailbox `0x1001_6000` (`04_RTL/peripheral/soc_mailbox.v`) with firmware
  completion word `{magic,test_id,epoch,status,version}` and `soc_status_monitor` validation
  (format/test_id/epoch/duplicate/conflict/PASS/FAIL; old WB magic ignored; scenario 5 FAIL path).
- Memory: `soc_memory_model` byte-addressable valid-mask model (`soc_memory_selftest` fault matrix),
  uncached firmware SRAM scenario1, active SRAM bench partial WSTRB/narrow/page-boundary, ROM
  write-ignored, ERR SLVERR expected-response policy (`soc_error_response_test`).
- Timer: accurate `timer_reg_block` RAL + `soc_timer_oracle` cycle model + expanded Timer APB
  bench (4 channels/reset/RO/reserved/load 0/1/max/mode/enable/mask/clear/event-priority/running reset).
- IRQ/PLIC: source/edge/time/epoch metadata, config-aware PLIC checks from passive probes,
  claim/complete events and `cg_plic`, scenario 6 threshold/enable mask/pending/priority order
  for sources 18..21; fixed-window PLIC SVA removed; observability limits documented.
- Bridge: AXI timer-window ↔ APB timer-slot correlation (`soc_bridge_checker`) in SoC env and
  bridge bench + synthetic fault-injection selftest.
- Tooling: reliable result protocol (Issue #1), build/firmware manifests, per-run result.json,
  manifest-driven layered suites, CI script `06_Tools_and_Scripts/ci/run_ci.sh`, tooling fixtures
  (`tooling_selftest.py`), per-run coverage snapshots + compatible merge (`merge_coverage.py`),
  SVA activation extraction (`extract_assertion_activation.py`).
- Teaching/process: learning guide corrected (RAL task/function, model distinctions, stale WB magic
  text, exercises with preconditions/expected/fault/observation; evidence distinctions).

## 3. Executed Commands and Evidence

```bash
# final COV=1 build
COV=1 ./06_Tools_and_Scripts/compile/compile.sh ensure
# layered suites (no-compile after build)
python3 06_Tools_and_Scripts/regression/regress.py --suite tooling_selftest --no-compile  # 1/1 PASS
python3 06_Tools_and_Scripts/regression/regress.py --suite env_selftest --no-compile     # 7/7 PASS
python3 06_Tools_and_Scripts/regression/regress.py --suite ip_directed --no-compile      # 4/4 PASS
python3 06_Tools_and_Scripts/regression/regress.py --suite soc_smoke --no-compile        # 1/1 PASS
python3 06_Tools_and_Scripts/regression/regress.py --suite soc_directed --no-compile     # 6/6 PASS
python3 06_Tools_and_Scripts/regression/regress.py --suite nightly_random --no-compile   # 3/3 PASS
./06_Tools_and_Scripts/coverage/gen_coverage_report.sh
```

- Per-run evidence: committed package `07_Regression_Result/final_evidence/` (21 run result.json +
  logs, summaries, tooling result, `SUMMARY.md`); source working copy under
  `05_Verification/work/runs/<run_id>/result.json` includes run/test/seed/scope/
  coverage_eligible/git commit+dirty/tool/build/firmware/command/timing/exit code/UVM counts/checker/
  firmware status/pending/log/coverage snapshot paths.
- Regression summaries: `07_Regression_Result/regression_summary/summary_<suite>.txt`;
  `tooling_selftest_result.json` in `07_Regression_Result/tooling_selftest/`.
- Coverage merge manifest: `05_Verification/05_Coverage/coverage_merge_manifest.json`
  (14 selected run IDs/cm_names/test/seed/scope/snapshot hashes/build/firmware/git; 7 excluded
  env_selftest runs with reason `not_dut_coverage_eligible`).
- Assertion evidence: `05_Verification/05_Coverage/assertion_activation.md` and `coverage_report/asserts.txt`.
- Minimal Verilog TB: `make -C sim run` PASS (scenario 0 mailbox completion, ~9.9k cycles; re-verified
  after mailbox TB update).

## 4. Bug / Issue Closure and Waivers

- `08_Analysis_and_Signoff/07_Bug_Closure/bug_list.md`: Issue #1 parser/runner closure (BUG-003),
  EV-06 completion (BUG-004), EV-07 memory/error response (BUG-005/006), EV-08 Timer (BUG-007),
  EV-09 PLIC/bridge/handler (BUG-008/009), OBS-001 closed with EV-07 uncached path evidence.
- `08_Analysis_and_Signoff/08_Waiver_List/waiver_list.md`: W-101 DMA/low-power scope,
  W-102 VCS UPF environment limitation, W-103 EXOKAY/DECERR coverage scope (bins retained);
  old W-002 cache-hit SRAM waiver **REVOKED** (REQ-MEM-002/003/004 closed by scenario1 + model);
  each entry has requirement/bin, justification, owner, baseline, review status, invalidation.
- `08_Analysis_and_Signoff/07_Bug_Closure/ip_cases.md`: IP-001 `axi_slave128`/`axi_rom128`
  full SIZE/BURST/INCR contract open/blocked; IP-002 SRAM 32MB window/alias open/blocked;
  IP-003 PLIC observation limitation documented. Unresolved items are not waived by checker relaxation.
- Historical 8/8 PASS / 63.64% reports retained with commit `935d449`/scope/run context in
  `05_Verification/05_Coverage/historical_baseline.md`; not current acceptance.

## 5. Remaining Blockers / Not Run

1. IP-001/IP-002 external RTL contract confirmation beyond exercised traffic (FIXED/WRAP/long bursts,
   full 32MB SRAM alias/capacity) — OPEN/BLOCKED; targeted active bench cases/fixes required.
2. 14 AXI stability SVA vacuous in current DUT/active legal traffic (no VALID&&!READY stall);
   alt-interface protocol selftest verifies logic but DUT/IP stall stimulus is a future active bench item.
3. Uncovered `cg_axi` bins (FIXED/long burst, W-before-AW/gap/stall subset, strobe/lane crosses)
   tracked with closure actions; no 100% C910-wide target for minimal scope.
4. Lint baseline has known reviewed/unreviewed SpyGlass errors (see root README/Lint README);
   formal/CDC/RDC/UPF flows are not implemented/not run in this phase; W-102 documents VCS UPF limitation.
5. DMA/power/stress old placeholders: DMA/power NOT_IMPLEMENTED (out of scope); stress replaced by
   real seeded randomized scenario7 nightly_random (3 seeds). Full overnight random/ISS comparison remains future work.

## 6. Signoff Checklist

- [x] Contract/requirements/traceability documented (EV-00, EV-11)
- [x] Reliable result protocol and tooling fixtures executed (Issue #1, EV-01/02, tooling 27/27)
- [x] Protocol/checker selftests positive+negative PASS (EV-03/04/10)
- [x] Reset/completion lifecycle and FAIL/timeout paths verified (EV-05/06)
- [x] Memory/Timer/IRQ/PLIC/bridge independent checkers + fault injection PASS (EV-07/08/09)
- [x] Manifest/layered suites/CI script executed; DMA/power tracked NOT_IMPLEMENTED (EV-12)
- [x] Learning guide corrected with runnable exercises/evidence distinctions (EV-13)
- [x] Waiver/bug/IP case closure with baseline/invalidation conditions (EV-14)
- [ ] Full external RTL contract IP-001/IP-002 and remaining lint/formal/CDC/UPF signoff (future; tracked blockers)
