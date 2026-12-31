# Verification Strategy — Minimal C910 SoC

Requirement IDs and the protocol/scope contract are defined in
`Verification_Requirements.md`; Issue #2 EV tasks in
`Verification_Environment_Spec.md` Section 6 track implementation gaps.

## 1. Goals

1. Verify the minimal SoC integration end-to-end with an industry-standard
   UVM 1.2 environment (agents, scoreboard, RAL, SVA, coverage, regression).
2. Combine two stimulus sources used in real SoC verification:
   - **C firmware** running on the C910 core (software-driven stimulus, self-checks)
   - **UVM virtual sequences** (reset control, expectation checks, synchronization)
3. Establish a reusable, extensible verification skeleton for future features
   (DMA, low power, more peripherals).

## 2. Methodology Overview

| Area | Approach |
|---|---|
| Testbench framework | UVM 1.2 on VCS-MX O-2018.09-1 (`-ntb_opts uvm-1.2`) |
| DUT integration | `tb_top.sv` instantiates `soc_top`; internal buses probed by hierarchical assigns into SV interfaces |
| Bus agents | Passive AXI monitor (CPU BIU), passive APB monitor (bridge→timer), passive IRQ monitor |
| Reset agent | Active reset driver + sequencer (`clk_rst_if`) |
| Stimulus generation | C firmware images (`inst.pat` / `data.pat`) loaded by backdoor into ROM/SRAM at t=0; virtual sequences control reset and checks |
| Checking | UVM scoreboard (address/response policy, APB read-back, IRQ/activity counts, byte-addressable memory model, ERR SLVERR policy) + completion mailbox `soc_status_monitor` + config-aware PLIC IRQ monitor + AXI<->APB `soc_bridge_checker` + SVA assertions + firmware self-check |
| Reference model | `soc_memory_model` (bytes/valid mask/WSTRB/lane/burst/pat), `soc_timer_oracle` (cycle-oriented timer), `soc_ref_model` timer shadow + DPI-C helpers (address region decode, PLIC IRQ ID mapping) |
| Register model | Accurate UVM RAL (`timer_reg_block`: fields/reset/volatile/RO) with passive `uvm_reg_predictor` driven by APB monitor (no auto-predict) |
| Coverage | Covergroups: AXI protocol, APB protocol, bus/region cross, functional scenario + SVA |
| Regression | Python regression runner (`06_Tools_and_Scripts/regression/regress.py`) + log parser + urg coverage |
| Signoff | Coverage closure + bug closure + waiver tracking templates in `08_Analysis_and_Signoff/` |

## 3. Verification Levels

| Level | Description | In this project |
|---|---|---|
| L0 Block/Unit | Timer, bridges, memories | Standalone active IP benches (Timer APB, SRAM AXI, ROM AXI, bridge subsystem) + oracle/memory selftests |
| L1 Subsystem | `cpu_sub_system_axi` + interconnect + memory + timer | Covered by firmware-driven UVM tests |
| L2 SoC | `soc_top` full integration | Covered by directed SoC tests (smoke/bus/memory/interrupt/PLIC-sources/reset/error + DMA/power/stress placeholders) |
| L3 System | multi-SoC / UPF | Out of scope |

## 4. Stimulus Strategy

### 4.1 C firmware (software-driven stimulus)
- Firmware is compiled by `sw/Makefile` into:
  - `inst.pat` (`.text`/`.rodata`, linked at ROM 0x0)
  - `data.pat` (`.data`/`.bss`, linked at SRAM 0x40000)
- `tb_top.sv` loads both images via backdoor at time 0.
- `sw/test_min.c` is parameterized at runtime by the PS3 mailbox config
  (`{test_id, epoch, scenario, 0xA5}` and seed) and supports scenarios:
  0 full (memory+timer poll+timer IRQ), 1 memory only (D-cache disabled around
  SRAM writes so real AXI SRAM writes occur), 2 timer polling only, 3 timer
  interrupt/PLIC path only, 4 ERR-region load expecting SLVERR and handling
  C910 asynchronous load-bus-error exception, 5 deliberate FAIL path, 6 PLIC
  sources 18..21 threshold/enable mask/pending/claim/complete order.
- Normal return → crt0 `__exit` writes completion record to mailbox PS3
  (`0x1001_6000+0x00`: magic C/test_id/epoch/status 5A/version 1); failure
  jumps to `__fail` (status A5) and both paths park in self-loops; the old WB
  magic is not used for completion detection.

### 4.2 UVM virtual sequences
- `soc_base_vseq`: reset, wait firmware completion via `soc_shared_state`
  (set by `soc_status_monitor` from mailbox AXI writes), wait cycles
- `soc_smoke_vseq`: reset → wait firmware PASS
- `soc_reset_vseq`: extended reset hold + quiet output check + boot
- `soc_interrupt_vseq`: reset → wait PASS → assert IRQ counters non-zero
- `sram_check_vseq`: wait PASS → assert AXI SRAM traffic observed
- `timer_irq_wait_seq`: reusable wait until N timer IRQs observed
- Template active sequences: `apb_timer_cfg_seq`, `sram_rw_axi_seq`, `dma_transfer_seq`
  (compile-ready, used when active agents are added)

## 5. Checking Strategy

1. **Firmware completion protocol (EV-06)**
   - Firmware writes a 32-bit completion record to the dedicated APB PS3
     mailbox; `soc_status_monitor` checks magic/version/status/test_id/epoch/
     uniqueness, rejects malformed/wrong-test/stale-epoch/duplicate/conflict
     records, ends waiting promptly on FAIL, and ignores ordinary SRAM data
     (including legacy WB magic values).
   - Completion timeout bounded by `max_fw_cycles`; simulation watchdog and
     runner wall-clock timeout provide additional bounds.
   - Independent firmware scenarios are selected via manifest parameters
     (`sw_scenario`, `sw_test_id`, `sw_seed`) and run under dedicated tests.
2. **Protocol assertions (SVA)**
   - AXI: full payload knownness/stability, valid/ready handshake rules
   - APB: psel-gated setup→access, one-cycle access, payload stability, knownness
   - Reset: IRQ idle while reset asserted, AXI known after release
   - SoC: fixed wiring mapping `xx_intc_vld[5:2] == timer_irq` only; the old
     unconditional fixed-window PLIC propagation assertion was removed because
     delivery depends on runtime PLIC configuration. Config-aware PLIC checks
     run in `irq_monitor` using passive internal probes (enable/priority/
     threshold/pending/in-service/claim/complete for sources 18..21).
3. **Scoreboard/checker checks**
   - Every AXI transaction region-classified (DPI-C) and checked against address map
   - ERR-region policy: allowed only in negative tests and must observe SLVERR;
     unexpected OKAY fails (`soc_error_response_test`)
   - ROM/SRAM data correctness via byte-addressable `soc_memory_model` with
     valid-byte mask, WSTRB/lane/SIZE/burst address mapping and `SB_MEM` faults
   - APB accesses must target timer window; timer load/ctrl read-back compared with
     reference model shadow; Timer RAL passive predictor mirrors observed traffic
   - `soc_bridge_checker` correlates AXI timer-window and APB timer-slot
     transactions (address/direction/data/lane/WSTRB/response/epoch/count)
   - Per-test expected activity flags: AXI, APB, timer ops, SRAM access, timer IRQ,
     PLIC IRQ, PLIC all-source claim/complete, ERR SLVERR
4. **RAL prediction**
   - Passive predictor updates `timer_reg_block` mirrors from observed APB writes;
     reported in `[RAL]` log line at end of test (e.g. `t1_load=0x12c`).
5. **DPI-C reference model**
   - `dpi_soc_addr_region()` and `dpi_soc_plic_irq_id()` from C library
     `reference_model/dpi/soc_dpi_model.c`.

## 6. Coverage Strategy

- Code/functional coverage goals: see `05_Coverage/coverage_plan.md`.
- Current implementation: SystemVerilog covergroups sampled by
  `soc_coverage_collector` (functional-only by default). Optional VCS code coverage
  via `COV=1 compile.sh` (`-cm line+cond+fsm+tgl+branch`).
- Coverage reports generated by urg into `05_Coverage/coverage_report/`.
- Coverage closure: uncovered bins tracked in `08_Analysis_and_Signoff/05_Coverage_Closure/`.

## 7. Regression Strategy

- Layered suites defined in `test_manifest.json`/`regress.py`: `tooling_selftest`,
  `env_selftest`, `ip_directed`, `soc_smoke`, `soc_directed`, `nightly_random`
  (plus compatibility aliases `smoke`, `module`, `soc`, `stress`, `ip_bench`, `all`).
  Required missing cases fail gate; SKIP/NOT_IMPLEMENTED separately reported.
- CI stages via `06_Tools_and_Scripts/ci/run_ci.sh [tooling|smoke|directed|nightly|all]`:
  tooling fixtures no VCS; simulation stages compile/checker selftests/IP benches/SoC
  smoke/directed; nightly runs multi-seed random scenario7 + coverage merge/SVA evidence.
- Seeds passed via `--seeds`; each run uses `-cm_name <test>_seed<seed>` so
  functional coverage accumulates per test in `simv_uvm.vdb`.
- Logs copied to `07_Regression_Result/<suite>/`; summary written to
  `07_Regression_Result/regression_summary/`.
- Gate criteria for regression PASS (issue #1 reliable result protocol):
  simulator exit code 0, fresh valid log, unique Test Completion marker,
  final UVM `UVM_ERROR == 0` and `UVM_FATAL == 0`, required scoreboard/checker
  completion, no fatal/timeout signature, and no pending/empty suite.
- 当前固件完成判据：PS3 mailbox 完成记录通过 status monitor 校验（不再使用
  WB magic），FAIL 完成路径不被判 PASS。

## 8. Signoff Criteria (for this phase)

| Criterion | Target | Current |
|---|---|---|
| Implemented directed tests pass | All required layered suites pass | tooling 1/1 (27 fixtures), env_selftest 7/7, ip_directed 4/4, soc_smoke 1/1, soc_directed 6/6, nightly_random 3/3 PASS |
| Placeholder tests | Tracked as NOT_IMPLEMENTED/out-of-scope | dma / power NOT_IMPLEMENTED (not PASS evidence); old stress placeholder replaced by real seeded scenario7 nightly_random |
| SVA failures | 0 | 0; DUT assertions 58: 44 active, 14 vacuous (AXI stall activation open), 0 failed, 0 no-attempt; alt selftest 18 separate (`assertion_activation.md`) |
| UVM_ERROR/FATAL | 0 | 0 across all required suites |
| Functional coverage | Requirement traceable + closed/waived holes | COV=1 14 eligible runs merged: GROUP 94.05%, ASSERT 59.21%; bins/assertion holes tracked in coverage_closure_summary |
| Requirements traceability | Requirement -> stimulus/checker/coverage | EV-00..09 implemented/tested; refinement EV-11 |
| Bug closure | All found bugs fixed/waived with evidence | arready probe fixed; issue #1 PASS/FAIL fixed; issue #2 EV-06..09 checkers/tests fixed; waiver policy EV-14 |
