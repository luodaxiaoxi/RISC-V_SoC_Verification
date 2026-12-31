> **历史报告说明（2026-12-31）**：本报告记录 Issue #2 review commit `935d449` / Issue #1 修复前
> 的 8-test single-seed bring-up 基线（scope=8 runner tests incl. 3 placeholders）
> （旧 WB magic 完成检测 / 旧覆盖率 63.64%）。EV-06..EV-14 完成后当前流程已改为 PS3 mailbox
> 完成协议、字节内存模型、Timer oracle/精确 RAL、PLIC 配置感知检查、bridge checker 与
> 需求驱动 coverage/SVA evidence；当前基线为 tooling_selftest 1/1、env_selftest 7/7、
> ip_directed 4/4、soc_smoke 1/1、soc_directed 6/6、nightly_random 3/3，GROUP 94.05%、
> ASSERT 59.21%（详见根目录 README 与 `08_Analysis_and_Signoff/09_Final_Verification_Report/`）。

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
