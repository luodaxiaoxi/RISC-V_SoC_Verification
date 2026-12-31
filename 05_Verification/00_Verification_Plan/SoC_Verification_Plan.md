# SoC Verification Plan — Minimal C910 SoC

## 1. Document Information

| Item | Value |
|---|---|
| Project | RISC-V_SoC_Verification |
| DUT | `04_RTL/soc_top/soc_top.v` (minimal C910 SoC) |
| DUT version | openc910-based minimal integration |
| Verification methodology | UVM 1.2 + C firmware stimulus + SVA + coverage + DPI-C reference model |
| Simulator | Synopsys VCS-MX O-2018.09-1 |
| Contract | Protocol/scope/requirement IDs: `Verification_Requirements.md` (Issue #2 EV-00) |
| Status | Issue #2 EV-00..EV-14 complete; current COV=1 baseline: tooling_selftest 1/1 (27 fixtures), env_selftest 7/7, ip_directed 4/4, soc_smoke 1/1, soc_directed 6/6, nightly_random 3/3 PASS; GROUP coverage 94.05%, ASSERT 59.21%; DMA/power NOT_IMPLEMENTED/out-of-scope; open IP-001/002 and 14 vacuous AXI stability SVA tracked in coverage closure/signoff. |

## 2. DUT Overview

The DUT is a minimal SoC built by reusing T-Head openc910 RTL:

```
          +-------------------------------------------------------+
          |                 soc_top                               |
          |                                                       |
          |  +--------------------+    AXI     +----------------+ |
          |  | CPU subsystem      |==========>| axi_interconnect| |
          |  |  C910 cluster      |           |  (1M -> 4S)    | |
          |  |  (2 cores, L2,     |           +---+----+---+---+ |
          |  |   PLIC/CLINT/PMP)  |               |    |   |   | |
          |  +--------------------+               |    |   |   | |
          |        ^   ^                          |    |   |   | |
          |        |   |            s0:ROM --------+    |   |   | |
          |        |   |            s1:SRAM ------------+   |   | |
          |        |   |            s2:AXI->AHB->APB --------+   | |
          |        |   |            s3:AXI error --------------+ | |
          |        |   |                                          | |
          |        |   +-- irq_concentrator <-- timer_irq <-- timer (APB 0x10011000)
          |        +------ clk_rst_gen (clk/rst)                 |
          +-------------------------------------------------------+
```

### 2.1 Address Map

| Region | Range | Slave | Notes |
|---|---|---|---|
| ROM | `0x0000_0000 – 0x0003_ffff` | `axi_rom128` + `f_spsram_32768x128` | 256KB, reset vector 0x0 |
| SRAM | `0x0004_0000 – 0x0fff_ffff` | `axi_slave128` + `f_spsram_large` | 32MB behavioral RAM model |
| APB | `0x1000_0000 – 0x1fff_ffff` | `axi2ahb → ahb → ahb2apb → apb_bridge` | timer @ `0x1001_1000` |
| ERR | `0x2000_0000 – 0xff_ffff_ffff` | `axi_err128` | returns error response |

### 2.2 Interrupt Path

`timer.timer_int[3:0]` → `irq_concentrator` → `cpu_sub_system_axi.xx_intc_vld[5:2]`
→ openC910 `pad_plic_int_vld[2..5]` → PLIC source IDs 18..21 (timer1 = 18).

### 2.3 Features (RTL present)

| ID | Feature | Description |
|---|---|---|
| F-01 | C910 boot | Reset vector at 0x0, crt0 init, fetch from ROM, data/stack in SRAM |
| F-02 | AXI interconnect | 1 master (CPU BIU) → 4 slaves (ROM/SRAM/APB/ERR) with address decode |
| F-03 | AXI ROM slave | Read-only 128-bit AXI slave with burst support |
| F-04 | AXI SRAM slave | 128-bit AXI slave with byte strobe / wrap / burst support |
| F-05 | AXI error slave | Error response for unmapped accesses |
| F-06 | AXI→AHB→APB bridge | `axi2ahb` + `ahb` + `ahb2apb` + `apb_bridge` |
| F-07 | APB Timer | 4 channels, load/current/ctrl/clear/status + raw/clear-all |
| F-08 | Interrupt path | timer irq → concentrator → PLIC → CPU machine external irq |
| F-09 | Reset | Async assert / sync deassert reset via `clk_rst_gen` |
| F-10 | AHB error slave | `err_gen` on unused AHB window |

### 2.4 Features NOT in the minimal SoC (out of scope / placeholders)

| ID | Feature | Status |
|---|---|---|
| F-90 | DMA | `04_RTL/dma/` reserved, no RTL |
| F-91 | Low power / UPF | `04_RTL/low_power/` reserved, no RTL |
| F-92 | UART / GPIO / multi-BN peripherals | not integrated |
| F-93 | Dual core SMP | core1 held in reset in `cpu_sub_system_axi.v` |

## 3. Verification Scope

### 3.1 In Scope

1. Functional verification of the minimal SoC integration (boot, AXI/AHB/APB,
   ROM/SRAM, timer, interrupt path, reset).
2. Protocol checks on AXI (CPU BIU monitor interface) and APB (bridge → timer).
3. Firmware-driven SoC scenarios (bare-metal C tests compiled to `.pat` images).
4. Structural checks: IRQ mapping, address decode, reset behavior.
5. Function coverage, protocol coverage, cross coverage, SVA assertions.
6. Regression automation, log parsing, coverage report generation.

### 3.2 Out of Scope (for this phase)

- C910 internal pipeline exhaustive ISA verification (covered by upstream
  openc910 smart tests; only smoke-level reuse here).
- UPF power-aware simulation (tool/version limitation, no low-power RTL).
- DMA / low-power / additional peripherals (RTL not present yet).
- Gate-level simulation / timing.

## 4. Verification Items & Pass Criteria

| ID | Verification Item | Check | Pass Criteria |
|---|---|---|---|
| VI-01 | Firmware boots from ROM | UVM `wait_fw_done` sees `__exit` magic | Firmware PASS within cycle budget |
| VI-02 | SRAM read/write | Firmware self-check + AXI monitor counts SRAM accesses | Firmware PASS + AXI SRAM traffic > 0 |
| VI-03 | AXI address decode | Scoreboard classifies every AXI txn via DPI-C | No unmapped/error-region access in normal tests |
| VI-04 | AXI handshake protocol | `axi_protocol_assertions` SVA | 0 assertion failures |
| VI-05 | APB register access to timer | APB monitor + scoreboard timer op counts | Timer ops > 0, all APB addr in timer window |
| VI-06 | APB protocol | `apb_protocol_assertions` SVA | 0 assertion failures |
| VI-07 | Timer register read-back | Scoreboard + reference model shadow | Read data matches modeled load/ctrl |
| VI-08 | Timer IRQ → xx_intc_vld → PLIC → CPU | IRQ monitor + SVA + firmware handler | `timer_irq[0]`, `xx_intc_vld`, `plic_me` all observed, handler ID = 18 |
| VI-09 | Reset behavior | Reset sequence + reset assertions | Timer IRQ/AXI idle in reset; clean boot after release |
| VI-10 | RAL mirror tracking | `uvm_reg_predictor` on APB monitor | Timer load/ctrl mirror matches firmware writes |

> The checks above are the current bring-up baseline. The target requirements
> (byte-level memory data checking, dynamic Timer oracle, PLIC configuration
> causality, mailbox completion, protocol checker selftests, reset/drain
> lifecycle) are defined with IDs in `Verification_Requirements.md`; gaps and
> implementation stages are tracked in `Verification_Environment_Spec.md`
> Section 6 and Issue #2 EV-00..EV-14.

## 5. Test Scenarios (Summary)

| Test | Scenario | Status |
|---|---|---|
| `soc_smoke_test` | Reset + firmware boot + basic AXI/APB/IRQ activity | Implemented / PASS |
| `soc_bus_test` | AXI/APB activity + timer register accesses | Implemented / PASS |
| `soc_memory_test` | SRAM R/W via firmware + AXI SRAM access check | Implemented / PASS |
| `soc_interrupt_test` | Timer P1 IRQ → PLIC → CPU handler | Implemented / PASS |
| `soc_reset_test` | Extended reset hold, quiet outputs, boot after reset | Implemented / PASS |
| `soc_dma_test` | Placeholder (no DMA in minimal SoC) | NOT_IMPLEMENTED (manifest out_of_scope; not run as PASS evidence) |
| `soc_power_test` | Placeholder (no low-power RTL) | NOT_IMPLEMENTED (manifest out_of_scope; not run as PASS evidence) |
| `soc_stress_test` | Real seeded randomized SRAM/Timer traffic (scenario 7) | IMPLEMENTED (nightly_random seeds 1/2/3 PASS) |

Detailed matrix in `06_Testplan/SoC_Testplan.md`.

## 6. Deliverables

- `05_Verification/01_UVM_Environment/` — UVM environment
- `05_Verification/02_Sequence/` — sequences / virtual sequences
- `05_Verification/03_Testcase/` — UVM tests
- `05_Verification/04_Assertion/` — SVA bind/assertion modules
- `05_Verification/05_Coverage/` — coverage model, collector, report
- `05_Verification/06_Testplan/SoC_Testplan.md`
- `05_Verification/07_Test_Report/` — smoke/regression report + template
- `06_Tools_and_Scripts/` — compile / simulation / regression / coverage / lint scripts
- `07_Regression_Result/` — regression logs & summaries
- `08_Analysis_and_Signoff/` — lint/formal/CDC/RDC/coverage/UPF/bug/waiver/signoff templates

## 7. Risks & Assumptions

- VCS 2018.09 cannot run UPF power-aware simulation; low-power verification is
  deferred until low-power RTL + newer tools are available.
- Firmware toolchain wrapper only supports standard RV64 instructions; tests
  using T-Head-only instructions need the official T-Head GCC.
- CPU caches are write-back: firmware stores may not appear as AXI writes
  (cache-line fills dominate). Cache-hit firmware self-check is **not** proof of
  the SRAM AXI write path and is not an acceptable waiver for SRAM write data
  checking; verification must use non-cacheable accesses or cache
  clean/invalidate/fence and read back through the slave with an independent
  byte-addressable model (REQ-MEM-002/003, EV-06/EV-07/EV-14).
- Minimal SoC does not expose internal buses as ports; UVM probes them via
  hierarchical assigns in `tb_top.sv`. If the SoC top gains explicit monitor
  ports, update `tb_top.sv` accordingly.
