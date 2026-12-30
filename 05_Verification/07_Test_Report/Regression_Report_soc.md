# SoC Regression Report — suite=soc

| Field | Value |
|---|---|
| Suite | `soc` |
| Seeds | 1 |
| Date | 2026-12-30 |
| Command | `python3 06_Tools_and_Scripts/regression/regress.py --suite soc --seeds 1` |
| Result | **8/8 PASS** |

## 1. Summary Table

| Test | Seed | UVM_ERROR | UVM_FATAL | Result |
|---|---|---|---|---|
| soc_smoke_test | 1 | 0 | 0 | PASS |
| soc_bus_test | 1 | 0 | 0 | PASS |
| soc_memory_test | 1 | 0 | 0 | PASS |
| soc_interrupt_test | 1 | 0 | 0 | PASS |
| soc_reset_test | 1 | 0 | 0 | PASS |
| soc_dma_test | 1 | 0 | 0 | PASS (placeholder) |
| soc_power_test | 1 | 0 | 0 | PASS (placeholder) |
| soc_stress_test | 1 | 0 | 0 | PASS (placeholder) |

## 2. Artifacts

- Logs: `07_Regression_Result/soc_regression/<test>_seed1.log`
- Summary: `07_Regression_Result/regression_summary/summary_soc.txt`,
  `latest_summary.txt`
- Seeds: `07_Regression_Result/seed_list/seeds_soc.txt`
- Coverage (merged over 8 tests): `05_Coverage/coverage_report/`
  (`Number of tests: 8`, functional score 63.64%)

## 3. Notes

- 5 functional tests exercise boot, AXI/APB, SRAM access, timer registers,
  timer→PLIC interrupt and reset behavior.
- 3 placeholder tests (DMA, power, stress) execute the smoke flow until the
  corresponding RTL features exist.
- Zero SVA assertion failures across all tests.
