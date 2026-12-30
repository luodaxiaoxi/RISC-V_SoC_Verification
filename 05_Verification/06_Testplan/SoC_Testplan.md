# SoC Test Plan — Minimal C910 SoC

## 1. Test Suite Overview

| Suite | Command | Tests |
|---|---|---|
| smoke | `regress.py --suite smoke` | `soc_smoke_test` |
| module | `regress.py --suite module` | bus, memory, interrupt, reset, dma, power |
| soc | `regress.py --suite soc` | all 8 tests |
| stress | `regress.py --suite stress --seeds 1,2,3` | `soc_stress_test` multi-seed |

Firmware used by all tests: `sw/test_min.c` → `sw/build/inst.pat`, `data.pat`.

## 2. Test Matrix

| Test | Directory | Stimulus | Main checks | Status |
|---|---|---|---|---|
| `soc_smoke_test` | `03_Testcase/smoke_test/` | reset + firmware boot; SRAM R/W, timer polling, timer IRQ | Firmware PASS, AXI activity, address ranges, SVA | PASS |
| `soc_bus_test` | `03_Testcase/bus_test/` | same firmware | AXI + APB activity, timer reg accesses, read-back vs ref model | PASS |
| `soc_memory_test` | `03_Testcase/memory_test/` | firmware SRAM patterns | AXI SRAM read/write observed + firmware PASS | PASS |
| `soc_interrupt_test` | `03_Testcase/interrupt_test/` | firmware timer IRQ → PLIC source 18 | `timer_irq[0]`/`xx_intc_vld`/`plic_me` observed + SVA mapping | PASS |
| `soc_reset_test` | `03_Testcase/reset_test/` | reset hold 40 cycles | timer_irq/AXI idle in reset, boot PASS after release | PASS |
| `soc_dma_test` | `03_Testcase/dma_test/` | placeholder | no DMA in minimal SoC; smoke flow | PASS (placeholder) |
| `soc_power_test` | `03_Testcase/power_test/` | placeholder | no low-power RTL; smoke flow | PASS (placeholder) |
| `soc_stress_test` | `03_Testcase/stress_test/` | placeholder extended timeout | smoke flow with 400k cycle budget | PASS (placeholder) |

## 3. Feature-to-Test-to-Coverage Traceability

| Feature (Plan ID) | Tests | Assertions | Coverpoints |
|---|---|---|---|
| F-01 C910 boot | smoke, bus, reset | reset release known | `cg_fw.cp_fw_result` |
| F-02 AXI interconnect | smoke, bus, memory | AXI stability | `axi_cov.cg_axi` (region, burst, len), `cross_cov` |
| F-03 AXI ROM | smoke, bus | AXI stability | `cp_region.rom` |
| F-04 AXI SRAM | smoke, memory | AXI stability | `cp_region.sram`, `expect_sram_access` |
| F-05 AXI error slave | (negative test TBD) | — | `cp_region.err`, `cp_resp.err` |
| F-06 AXI→AHB→APB bridge | bus, interrupt | APB setup→access etc. | `apb_cov.cg_apb` |
| F-07 APB Timer | bus, interrupt | APB checks | `cp_timer_reg`, `cx_dir_reg` |
| F-08 Interrupt path | interrupt | `a_xintc_map`, `a_timer0_to_plic` | `cg_irq`, `cg_fw.cp_plic` |
| F-09 Reset | reset | `a_rst_timer_idle`, `a_rst_xintc_idle`, `a_rst_release_known` | `cg_fw` |
| F-10 AHB err_gen | — | — | — |

## 4. Planned Additional Tests (roadmap)

| ID | Test | Description |
|---|---|---|
| T-01 | `soc_bus_error_test` | Firmware accesses `0x2000_0000` (ERR region) and expects AXI error response |
| T-02 | `soc_timer4_test` | Exercise all 4 timer channels, all registers, all interrupts (PLIC IDs 18..21) |
| T-03 | `soc_jtag_debug_test` | Connect JTAG debug agent (once added) for halt/step/reg access |
| T-04 | `soc_dma_test` (real) | When DMA RTL exists: memory-to-memory transfer with AXI scoreboard |
| T-05 | `soc_power_test` (real) | When low-power RTL + UPF exist: WFI, clock gating, power domain tests |
| T-06 | `soc_random_test` | Randomized firmware/sequence + ISS comparison via DPI-C |
