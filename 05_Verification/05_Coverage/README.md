# 05_Coverage

| 目录/文件 | 说明 |
|---|---|
| `functional_coverage/` | `soc_func_cov.svh`（场景/中断覆盖组）、`soc_coverage_collector.svh`（订阅 monitor 采样所有 covergroup） |
| `protocol_coverage/` | `axi_cov.svh`、`apb_cov.svh` |
| `cross_coverage/` | `cross_cov.svh`（总线类型 × 方向 × 地址区域） |
| `coverage_plan.md` | 覆盖率计划、需求驱动模型与当前覆盖结果/空洞 |
| `requirements_traceability.md` | 需求→刺激→checker→coverage/assertion→证据追踪表（EV-11） |
| `coverage_merge_manifest.json` | 兼容 eligible runs 合并清单（run IDs/cm_name/git/build/firmware/snapshot hash + excluded reasons） |
| `assertion_activation.md/.json` | SVA attempts/real successes/vacuous/failed 激活证据（EV-11/REQ-COV-004） |
| `coverage_report/` | urg 生成的 HTML+text 报告（`dashboard.html/txt`、`groups.txt`、`asserts.txt` 等） |
| `historical_baseline.md` | 历史 8-test/63.64% 基线的 commit/scope/run 说明（不作为当前验收） |

合并/报告流程（EV-11/EV-14）：
```bash
COV=1 ./06_Tools_and_Scripts/compile/compile.sh force
python3 06_Tools_and_Scripts/regression/regress.py --suite env_selftest --no-compile
python3 06_Tools_and_Scripts/regression/regress.py --suite ip_directed --no-compile
python3 06_Tools_and_Scripts/regression/regress.py --suite soc_smoke --no-compile
python3 06_Tools_and_Scripts/regression/regress.py --suite soc_directed --no-compile
python3 06_Tools_and_Scripts/regression/regress.py --suite nightly_random --no-compile
./06_Tools_and_Scripts/coverage/gen_coverage_report.sh
```
仅合并 PASS + `coverage_eligible` + 与当前 build/firmware/cov 匹配的 per-run snapshots；
env_selftest/tooling/失败运行不进入 DUT pass coverage。
