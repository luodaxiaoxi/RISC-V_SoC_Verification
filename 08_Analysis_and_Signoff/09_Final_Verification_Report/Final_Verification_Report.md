# Final Verification Report — Minimal C910 SoC (Phase 1)

## 1. Summary

| Item | Result |
|---|---|
| DUT | `04_RTL/soc_top/soc_top.v` (C910 + AXI ROM/SRAM + AXI→AHB→APB + timer) |
| Environment | UVM 1.2 (`05_Verification/01_UVM_Environment/`) |
| Regression | 8/8 tests PASS (`suite=soc`, seed 1) |
| UVM_ERROR / FATAL | 0 / 0 |
| SVA failures | 0 |
| Functional coverage | 63.64% (8 tests merged, pass criteria tracked in coverage_plan) |
| Test plan coverage | All Phase-1 implemented tests mapped in `06_Testplan/SoC_Testplan.md` |

## 2. Verified Features

- C910 boot from ROM, firmware execution and pass/fail signaling (magic WB data)
- AXI interconnect decode and AXI/AHB/APB path to APB timer
- AXI ROM/SRAM slave transactions (with write-back cache behavior noted)
- APB timer register access, polling, raw status/clear, RAL mirror tracking
- Timer interrupt → irq_concentrator → PLIC source 18 → CPU machine external IRQ
- Reset: extended reset hold, idle outputs during reset, clean boot after release
- Protocol assertions for AXI, APB, reset and SoC IRQ mapping

## 3. Open Items / Roadmap

1. Negative tests: AXI error region access (`0x2000_0000`), non-OKAY responses
2. Full 4-channel timer tests and remaining coverage holes
3. Active bus agents / JTAG debug agent; test firmware toolchain for T-Head ISA tests
4. DMA and low-power/UPF verification when RTL + tools are available
5. Optional: VCS code coverage run (`COV=1`), lint/formal/CDC flows
6. Multi-seed stress regression and ISS/DPI-C comparison for instruction-level checks

## 4. Signoff Checklist

- [x] Functional tests implemented and passing
- [x] Assertions enabled, zero failures
- [x] Test plan and coverage plan documented
- [x] Regression automation and results archived
- [x] Bug closure list reviewed
- [x] Waiver list documented
- [ ] Code coverage closure (Phase 2)
- [ ] Lint/Formal/CDC/RDC reports (Phase 2)
