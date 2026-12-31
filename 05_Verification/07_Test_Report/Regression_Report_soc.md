> **历史报告说明（2026-12-31）**：本报告记录 Issue #2 第二批之前 8 测试 bring-up 基线
> （旧 WB magic 完成检测 / 旧覆盖率 63.64%）。EV-06..09 完成后当前流程已改为 PS3 mailbox
> 完成协议、字节内存模型、Timer oracle/精确 RAL、PLIC 配置感知检查与 bridge checker，
> 最新回归基线为 soc 10/10、env_selftest 7/7、ip_bench 4/4（见根目录 README 与
> `05_Verification/00_Verification_Plan/Verification_Environment_Spec.md`）。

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
