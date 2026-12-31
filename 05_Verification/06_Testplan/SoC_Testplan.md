# SoC Test Plan — Minimal C910 SoC

## 1. Test Suite Overview

| Suite | Command | Tests |
|---|---|---|
| tooling_selftest | `regress.py --suite tooling_selftest --no-compile` | 27 parser/result/manifest/build/lint fixtures (no VCS) |
| env_selftest | `regress.py --suite env_selftest` | env/protocol/completion/memory/timer-oracle/bridge selftests + fw_fail |
| ip_directed | `regress.py --suite ip_directed` | Timer APB, SRAM AXI, ROM AXI, bridge/subsystem active benches |
| soc_smoke | `regress.py --suite soc_smoke` | `soc_smoke_test` |
| soc_directed | `regress.py --suite soc_directed` | bus, memory, interrupt, plic_sources, reset, error_response |
| nightly_random | `regress.py --suite nightly_random --seeds 1,2,3` | `soc_stress_test` scenario 7 real seeded random SRAM/Timer traffic |
| aliases | `smoke/module/soc/stress/ip_bench/all` | compatibility aliases; `all` lists NOT_IMPLEMENTED separately |

DMA/power are in manifest as `scope=out_of_scope`, `implemented=false`,
`status=NOT_IMPLEMENTED` and are not run as PASS evidence by required layered suites.
Firmware scenario7 random parameters are replayed from `SW_SEED`/result.json command. Required
missing manifest cases fail the gate; `SKIP/NOT_IMPLEMENTED` are reported separately.

Firmware used by directed tests: `sw/test_min.c` → `sw/build/inst.pat`, `data.pat`;
runtime scenario/test_id/seed come from manifest parameters via tb plusargs and
the PS3 completion mailbox config. Completion PASS/FAIL is written by crt0 to
the mailbox (not WB magic).

## 2. Test Matrix

| Test | Directory | Stimulus | Main checks | Status |
|---|---|---|---|---|
| `soc_smoke_test` | `03_Testcase/smoke_test/` | scenario 0: reset + full firmware (memory+timer poll+timer IRQ) | mailbox completion PASS, AXI/APB activity, address ranges, memory/bridge checkers, SVA | PASS |
| `soc_bus_test` | `03_Testcase/bus_test/` | scenario 2: timer polling | AXI + APB activity, timer reg accesses, RAL/read-back, bridge correlation | PASS |
| `soc_memory_test` | `03_Testcase/memory_test/` | scenario 1: uncached SRAM R/W | AXI SRAM write/read observed + byte memory model checks `SB_MEM` | PASS |
| `soc_interrupt_test` | `03_Testcase/interrupt_test/` | scenario 3: timer IRQ → PLIC source 18 | source/edge/epoch metadata, config-aware PLIC checks, claim/complete | PASS |
| `soc_plic_sources_test` | `03_Testcase/interrupt_test/` | scenario 6: PLIC sources 18..21 | threshold/enable mask, pending retention, priority order claim/complete | PASS |
| `soc_reset_test` | `03_Testcase/reset_test/` | scenario 0 + extended hold + mid-traffic reset | quiet reset, epoch 1→2, in-flight cancel, restart mailbox PASS | PASS |
| `soc_error_response_test` | `03_Testcase/bus_test/` | scenario 4: ERR region load | expected SLVERR observed/handled via trap, firmware PASS | PASS |
| `soc_completion_selftest` | `03_Testcase/env_selftest/` | synthetic completion words | malformed/wrong-test/epoch/duplicate/conflict/PASS/FAIL/old magic ignored | PASS (selftest) |
| `soc_fw_fail_test` | `03_Testcase/env_selftest/` | scenario 5 deliberate fail | FAIL completion ends wait promptly, not PASS | PASS |
| `soc_memory_selftest` | `03_Testcase/env_selftest/` | synthetic model items | pat/WSTRB/lane/burst/mask/fault injection/ERR policy | PASS (selftest) |
| `soc_timer_oracle_selftest` | `03_Testcase/env_selftest/` | oracle stepping | enable/mode/count/mask/clear/priority/load0-max/fault | PASS (selftest) |
| `soc_bridge_selftest` | `03_Testcase/env_selftest/` | synthetic AXI/APB pairs | positive + injected addr/dir/data/lane/resp/epoch/count faults | PASS (selftest) |
| `soc_timer_apb_bench_test` | `03_Testcase/ip_bench/` | active APB timer bench | 4ch reset/RO/reserved/load/mode/mask/clear/running reset + RAL predictor | PASS |
| `soc_sram_axi_bench_test` | `03_Testcase/ip_bench/` | active AXI SRAM bench | single/burst R/W + memory model byte counts | PASS |
| `soc_rom_axi_bench_test` | `03_Testcase/ip_bench/` | active AXI ROM bench | pattern read + write-ignored | PASS |
| `soc_bridge_bench_test` | `03_Testcase/ip_bench/` | active AXI→AHB→APB→timer | bridge checker 4/4 matches + RAL mirror | PASS |
| `soc_dma_test` | `03_Testcase/dma_test/` | placeholder | no DMA in minimal SoC; manifest NOT_IMPLEMENTED | NOT_IMPLEMENTED (not PASS evidence) |
| `soc_power_test` | `03_Testcase/power_test/` | placeholder | no low-power RTL; manifest NOT_IMPLEMENTED | NOT_IMPLEMENTED (not PASS evidence) |
| `soc_stress_test` | `03_Testcase/stress_test/` | scenario 7 seeded random SRAM/Timer traffic | firmware PASS + AXI/APB/memory/bridge checks | PASS (nightly_random seeds 1..3) |

## 3. Feature-to-Test-to-Coverage Traceability

| Feature (Plan ID) | Tests | Assertions | Coverpoints |
|---|---|---|---|
| F-01 C910 boot | smoke, bus, reset | reset release known | `cg_fw.cp_fw_result` |
| F-02 AXI interconnect | smoke, bus, memory | AXI stability | `axi_cov.cg_axi` (region, burst, len), `cross_cov` |
| F-03 AXI ROM | smoke, bus | AXI stability | `cp_region.rom` |
| F-04 AXI SRAM | smoke, memory | AXI stability | `cp_region.sram`, `expect_sram_access` |
| F-05 AXI error slave | error_response | — | `cp_region.err`, `cp_resp.err` |
| F-06 AXI→AHB→APB bridge | bus, interrupt, plic_sources, bridge bench/selftest | APB setup→access + `soc_bridge_checker` | `apb_cov.cg_apb`, `BRG_SUMMARY` |
| F-07 APB Timer | bus, interrupt, plic_sources, timer bench | APB checks, RAL/oracle selftests | `cp_timer_reg`, `cx_dir_reg`, `cg_plic` |
| F-08 Interrupt path | interrupt, plic_sources | `a_xintc_map`, config-aware PLIC monitor checks | `cg_irq`, `cg_plic`, `cg_fw.cp_plic` |
| F-09 Reset | reset | `a_rst_timer_idle`, `a_rst_xintc_idle`, `a_rst_release_known` | `cg_fw` |
| F-10 AHB err_gen | — | — | — |

## 4. Planned Additional Tests (roadmap)

| ID | Test | Description |
|---|---|---|
| T-01 | `soc_error_response_test` | Implemented (scenario 4): ERR-region load expects SLVERR and trap recovery |
| T-02 | `soc_plic_sources_test` + Timer APB bench | Implemented (scenario 6 + bench): 4 timer channels/registers, PLIC IDs 18..21 threshold/enable mask/claim/complete |
| T-03 | `soc_jtag_debug_test` | Connect JTAG debug agent (once added) for halt/step/reg access |
| T-04 | `soc_dma_test` (real) | When DMA RTL exists: memory-to-memory transfer with AXI scoreboard |
| T-05 | `soc_power_test` (real) | When low-power RTL + UPF exist: WFI, clock gating, power domain tests |
| T-06 | `soc_random_test` | Randomized firmware/sequence + ISS comparison via DPI-C |

## 5. Current Coverage / Evidence (EV-11/EV-14)

- COV=1 final baseline: 14 eligible runs merged (coverage_merge_manifest.json),
  GROUP 94.05% (cg_apb/cg_plic/cg_reset/cg_irq/cg_bus 100%, cg_axi 70.88%, cg_fw 87.50%),
  ASSERT 59.21% (DUT assertions 58: 44 active, 14 vacuous AXI stability, 0 failed, 0 no-attempt).
- Requirement traceability: `05_Verification/05_Coverage/requirements_traceability.md`.
- Open bins/assertions and closure actions: `08_Analysis_and_Signoff/05_Coverage_Closure/coverage_closure_summary.md`.
- External RTL dependencies: `08_Analysis_and_Signoff/07_Bug_Closure/ip_cases.md` (IP-001/IP-002/IP-003).
