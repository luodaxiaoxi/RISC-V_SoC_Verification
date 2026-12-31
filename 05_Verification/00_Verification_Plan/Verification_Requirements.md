# Verification Requirements and Scope Contract

| Item | Value |
|---|---|
| Project | RISC-V_SoC_Verification (minimal C910 SoC) |
| Document | Verification Requirements / Scope Contract |
| Baseline | Post-issue-#1 working baseline (`3f02c34` and later) |
| Issue | #2 (EV-00 requirement baseline) |
| Status | Living document; requirements are the target contract, implementation gaps are tracked in Section 6 |

This document defines the verification contract for the current minimal SoC scope.
It is derived from the architecture/Timer specifications and AXI/APB contract
intent, not from whatever the current RTL happens to pass. Known RTL limitations
are recorded as open dependencies in Section 7; checkers must not be relaxed to
hide them.

## 1. Current Scope

### 1.1 In scope

| Block / interface | Included | Notes |
|---|---|---|
| C910 Core0 CPU subsystem | Yes | Boot from ROM, firmware-driven bus/IRQ/reset scenarios |
| AXI interconnect (1M -> 4S) | Yes | ROM, SRAM, APB bridge, ERR slave windows |
| Boot ROM (`axi_rom128`) | Yes | Read-only, 0x0000_0000 – 0x0003_ffff |
| System SRAM (`axi_slave128` + `f_spsram_large`) | Yes | 0x0004_0000 – 0x0fff_ffff |
| AXI->AHB->APB bridge | Yes | `axi2ahb`, `ahb`, `ahb2apb`, `apb_bridge` |
| APB Timer (`04_RTL/peripheral/timer.v`) | Yes | 4 channels, stride 0x14 |
| IRQ concentrator / PLIC path | Yes | Timer IRQ0..3 -> xx_intc_vld[5:2] -> PLIC sources 18..21 |
| Clock / reset (`clk_rst_gen`) | Yes | Active-low reset, async assert / sync release |
| ERR AXI slave (`axi_err128`) | Yes | Expected error response required by negative tests |

### 1.2 Out of scope / not implemented

| Item | Status | Handling |
|---|---|---|
| Core1 / SMP | Core1 held in reset | Documented; not verified as dual-core |
| DMA | No RTL (`04_RTL/dma/` placeholder) | `NOT_IMPLEMENTED` in manifest |
| Low power / UPF | No RTL; VCS O-2018.09 lacks UPF flow | `OUT_OF_SCOPE` / `NOT_IMPLEMENTED` |
| JTAG debug | Tied off at `soc_top` | `OUT_OF_SCOPE` |
| UART / GPIO / watchdog | Not integrated | `OUT_OF_SCOPE` |
| Full CPU ISA verification | Upstream openC910 responsibility | Only smoke-level integration check here |
| Gate-level / timing | Not part of this baseline | Future work |

## 2. AXI Contract (CPU BIU Master)

The monitored interface is a 40-bit address, 128-bit data AXI4 master interface
(CPU BIU) with an 8-bit synthetic WID adaptation. It is **not** AXI4-Lite.

| ID | Requirement |
|---|---|
| REQ-AXI-001 | Address width is 40 bits; data width is 128 bits; WSTRB is 16 bits (one per data byte). |
| REQ-AXI-002 | Read and write channels follow AXI4 VALID/READY handshake rules; VALID and payload remain stable while VALID && !READY. |
| REQ-AXI-003 | `SIZE` selects 1/2/4/8/16 bytes (0..4); address alignment and 4KB burst-boundary rules follow AXI4 for the supported transfer subset. |
| REQ-AXI-004 | `BURST` supports AXI4 FIXED/INCR/WRAP semantics where issued; `LEN` transfers exactly `LEN+1` beats per transaction for INCR/WRAP. |
| REQ-AXI-005 | `AW` and `W` channels are captured independently; write data bursts follow AW acceptance order (no write interleaving in this AXI4 subset). |
| REQ-AXI-006 | `WID` is synthesized by `wid_for_axi4` from the FIFO of accepted `AWID` values; it identifies the corresponding AW transaction in order and is not a general AXI3 write-interleaving ID. |
| REQ-AXI-007 | Read responses are matched by `RID`; multiple outstanding transactions are allowed. Same-ID responses must return in request order. Different-ID responses may return out of order and must not be rejected solely for cross-ID reordering. |
| REQ-AXI-008 | Write responses are matched by `BID`; same-ID ordering rules apply. |
| REQ-AXI-009 | Every R burst terminates with `RLAST` exactly on beat `LEN`; every W burst terminates with `WLAST` exactly on beat `LEN`. Missing/early LAST and excess beats are protocol errors. |
| REQ-AXI-010 | Per-beat `RRESP` and transaction `BRESP` are preserved and checked; an OKAY last beat must not hide an earlier error beat. |
| REQ-AXI-011 | Responses without an outstanding request, with an unknown ID, or left pending at end of test/quiesce are errors. |
| REQ-AXI-012 | VALID-qualified payload fields must be known (no X/Z) when sampled; invalid cycles are not checked for payload validity. |
| REQ-AXI-013 | Legal accesses to ROM/SRAM/APB windows return the expected response (currently OKAY for normal accesses); accesses to the ERR window `0x2000_0000 – 0xff_ffff_ffff` are expected to return SLVERR (`2'b10`) per `axi_err128.v`. The expected response is a policy, not "always DECERR". |
| REQ-AXI-014 | Assertion of reset cancels in-flight transactions; monitors drop active queues and mark them cancelled. No stale response may be accepted as a new transaction after reset. |
| REQ-AXI-015 | After reset release the interface is quiescent and clean until a new valid transfer is driven. |
| REQ-AXI-016 | Protocol checkers must have positive (legal traffic, zero false errors) and negative (fault injection detected by the specified report ID/count) self-tests. |

## 3. APB Contract (Bridge Master -> Timer Slot)

The current bridge/timer interface has no `PREADY` or `PSLVERR` ports. Do not add
non-existent DUT signals to the contract or assertions.

| ID | Requirement |
|---|---|
| REQ-APB-001 | APB transfer consists of a SETUP cycle (`PSEL=1, PENABLE=0`) followed by an ACCESS cycle (`PSEL=1, PENABLE=1`); ACCESS without SETUP is a protocol error. |
| REQ-APB-002 | The interface is fixed two-cycle with no wait states; `PENABLE` may not remain asserted across consecutive transfers without a new SETUP phase. |
| REQ-APB-003 | `PWRITE`, `PADDR` and `PWDATA` remain stable from SETUP through ACCESS; changes are protocol errors. |
| REQ-APB-004 | Read data `PRDATA` is sampled during ACCESS; writes use 32-bit `PWDATA`. |
| REQ-APB-005 | There is no `PSLVERR`; out-of-range/illegal behavior is defined by the Timer IP specification, not by inventing an APB error response. |
| REQ-APB-006 | Only the timer slot `PSEL2` is connected to the Timer in this minimal SoC; shared `PENABLE` activity when `PSEL2=0` must not trigger timer-slot assertions or transactions. |
| REQ-APB-007 | APB transactions are reported only after a complete SETUP+ACCESS pair; incomplete transfers and payload changes are detected. |
| REQ-APB-008 | Timer register decode follows `timer.v` (channel stride 0x14; low-offset decode mirrors as documented in the Timer IP spec); verification checks legal registers and documented mirror/reserved behavior. |

## 4. Memory, Bridge and Timer Requirements

| ID | Requirement |
|---|---|
| REQ-MEM-001 | ROM is read-only and returns the firmware image loaded at reset vector; writes to ROM do not modify stored data. |
| REQ-MEM-002 | SRAM data correctness is checked at byte granularity using address, SIZE, burst/lane and WSTRB; valid-byte masks distinguish initialized and uninitialized bytes. |
| REQ-MEM-003 | SRAM write-check scenarios must make stores visible on the AXI SRAM slave (non-cacheable access or cache clean/invalidate/fence followed by read-back). CPU cache-hit read-back alone is not SRAM write-path evidence. |
| REQ-MEM-004 | Byte, halfword, word and doubleword accesses plus WSTRB lane combinations and address boundaries are verified; wrong data/address/WSTRB must fail the independent model check. |
| REQ-MEM-005 | ERR-region negative tests expect SLVERR response and PASS when the specified error response is observed; an unexpected OKAY must FAIL. |
| REQ-BRG-001 | Bridge checker correlates upstream AXI and downstream APB transactions: address conversion, direction, data/lane, operation count and response/status. |
| REQ-BRG-002 | Matching counts on both sides alone is insufficient evidence of correct conversion; injected address/data/response conversion faults must be detected. |
| REQ-TIM-001 | Timer has 4 independent channels at base `0x1001_1000` with 0x14 stride; registers follow `02_IP_Specification/Peripheral/Timer/Timer_IP_Spec.md`. |
| REQ-TIM-002 | LOAD_COUNT reset 0 (RW); CURRENT_VALUE reset `0xffffffff` (RO); CTRL only bits [2:0] implemented (EN, MODE, INT_MASK); INT_CLEAR read returns 0 and clears status; INT_STATUS is raw pending status. |
| REQ-TIM-003 | Timer oracle models enable edges, counter cadence, MODE reload behavior (0: reload 0xffffffff; 1: reload LOAD_COUNT), mask/mask-clear, raw pending, per-channel/global clear, reset and same-cycle clear-vs-event priority. |
| REQ-TIM-004 | Writes to RO fields and reserved bits follow the Timer spec; APB sampling vs counter update ordering is explicitly defined in the oracle. |
| REQ-IRQ-001 | Timer channel `timer_irq[3:0]` maps to `xx_intc_vld[5:2]` and PLIC sources 18..21 (`pad_plic_int_vld[i]` -> source `16+i`). |
| REQ-IRQ-002 | IRQ monitor reports source, edge, time and reset epoch; Timer model predicts interrupt events. |
| REQ-IRQ-003 | PLIC delivery checks depend on actual enable/priority/threshold/in-service configuration; tests must cover masked (no delivery expected) and enabled (claim/complete) cases. |
| REQ-IRQ-004 | PLIC is inside the CPU subsystem; external probes cannot observe all internal configuration/claim traffic. Observation limitations must be documented; use reliable passive probes, firmware-observed events or layered tests. Implementation probes only timer sources 18..21 + hart0 M-mode pending/enable/active/priority/threshold/claim/complete; other sources/contexts/harts are out of observation scope (documented in Verification_Environment_Spec.md Section 6). |

## 5. Reset, Completion, Tool and Coverage Requirements

| ID | Requirement |
|---|---|
| REQ-RST-001 | Reset assertion and release follow the async-assert/sync-release contract; reset driver release is free of posedge sampling races. |
| REQ-RST-002 | Reset is broadcast as an event with kind and epoch to monitor, RAL, reference model, scoreboard and status/completion logic. |
| REQ-RST-003 | Mid-traffic reset covers AXI outstanding, APB, running Timer and pending IRQ; in-flight cancellation and memory persistence rules are defined and checked. |
| REQ-RST-004 | Reset quiesce/drain is bounded within run_phase before objection drop; check_phase checks residual transactions; fixed blind delays or forced reset may not hide leftovers. |
| REQ-RST-005 | Simulation-time watchdog and runner wall-clock timeout terminate and FAIL on clock stop or never-returning response. |
| REQ-COMP-001 | Firmware completion uses a dedicated, observable mailbox/tohost event (test_id, epoch, PASS/FAIL), not arbitrary internal writeback data matching a magic value. |
| REQ-COMP-002 | Status monitor reports unique completion matching test_id/epoch; duplicate, conflicting, stale-epoch or wrong-test completion is an error. FAIL ends waiting promptly; ordinary data equal to old magic does not end the simulation. |
| REQ-COMP-003 | Completion transport guarantees visibility to the observer across cache/fence/park paths; success path cannot fall through into the failure path. |
| REQ-COMP-004 | Independent firmware/scenarios exist for memory, timer, IRQ, error response and warm reset; random parameters affect real legal traffic/config/latency/reset timing and are replayable. |
| REQ-TOOL-001 | Regression PASS requires simulator exit 0, fresh valid log, unique completion marker, final UVM ERROR=0/FATAL=0, required checker completion, no pending transaction and no timeout (see issue #1 implementation). |
| REQ-TOOL-002 | Build/firmware manifests cover RTL/UVM/headers/nested filelists, macros, tool version, compile/coverage options and firmware; default flows ensure freshness. |
| REQ-TOOL-003 | Compile/firmware failure may not leave a reusable success marker; ELF/inst.pat/data.pat are generated and validated as a group. |
| REQ-TOOL-004 | Each run has a unique run_id/workspace and result.json with exact command, build/firmware hash, seed, exit code, UVM counts, log/coverage paths; parallel runs do not overwrite logs/coverage. |
| REQ-TOOL-005 | Required manifest cases missing from a gate fail the gate; SKIP/NOT_IMPLEMENTED are tracked separately. Placeholder lint that executes nothing may not report PASS. |
| REQ-COV-001 | Coverage is requirement-driven and traceable requirement -> stimulus -> checker -> bin/cover property -> result. |
| REQ-COV-002 | AXI coverage separates OKAY/EXOKAY/SLVERR/DECERR; EXOKAY is not an error; coverage includes outstanding, cross-ID order, AW/W order, stall, lane/strobe, boundary and in-traffic reset. |
| REQ-COV-003 | APB coverage includes 4 channels' current/clear/status and global summary; Timer-specific bins are not unreachable non_timer duplicates. |
| REQ-COV-004 | SVA attempt/non-vacuous activation evidence is recorded; zero failures does not prove antecedents fired. |
| REQ-COV-005 | Per-run coverage is kept separately; merges only combine compatible build/config/model runs and record run IDs; failed/framework-selftest runs are not counted as DUT pass coverage. |

## 6. Implementation Gap Map (Issue #2 EV Tasks)

| EV | Requirement areas | Planned evidence |
|---|---|---|
| EV-00 | Scope/protocol contract | This document, updated Environment Spec/SoC spec |
| EV-01 | REQ-TOOL-001/004 | Shared result module, run_id/result.json, manifest completion criteria |
| EV-02 | REQ-TOOL-002/003/004 | Build/firmware manifests, check_env, Makefile ensure_build, parallel isolation |
| EV-03 | REQ-AXI-001/012, config contract | Typed per-agent cfg, VIF binding isolation, item copy/compare/print |
| EV-04 | REQ-AXI-002..011/016, REQ-APB-001..008 | Monitor/SVA fixes, negative protocol selftest TB |
| EV-05 | REQ-RST-001..005 | Reset controller/epoch broadcast, quiesce/drain, watchdogs |
| EV-06 | REQ-COMP-001..004 | Completion mailbox/protocol, independent firmware scenarios |
| EV-07 | REQ-MEM-001..005 | Byte-addressable memory model, data scoreboard, uncached SRAM write tests |
| EV-08 | REQ-TIM-001..004 | Accurate Timer RAL fields and dynamic oracle tests |
| EV-09 | REQ-IRQ-001..004, REQ-BRG-001..002 | IRQ causality/PLIC config tests, bridge end-to-end checker |
| EV-10 | Active IP benches | Timer APB/ROM-SRAM AXI/bridge subsystem benches |
| EV-11 | REQ-COV-001..005 | Coverage model/tracking/merge updates |
| EV-12 | REQ-TOOL-005 | Manifest, layered suites, CI scripts |
| EV-13 | Teaching correctness | Learning guide and runnable exercises |
| EV-14 | Signoff/waivers | Waiver/evidence review, RTL dependency tracking |

## 7. Open RTL Dependencies (do not relax checkers)

1. `04_RTL/memory/axi_slave128.v` and `axi_rom128.v`: SIZE/BURST/INCR address
   generation behavior must be checked against the AXI contract; any DEFECT is
   tracked as an IP case. Unresolved items remain FAIL/BLOCKED, not waived by
   weakening the checker.
2. SRAM large-window decode versus internal `f_spsram_large` capacity/alias
   semantics must be confirmed and documented; tests must not assume memory
   beyond implemented capacity without a clear expectation.
3. CPU write-back cache means firmware stores may not appear as AXI writes
   until clean/fence; cache-hit self-check is not proof of the SRAM AXI write
   path (EV-06/EV-07 will add proper uncached/fence scenarios).
