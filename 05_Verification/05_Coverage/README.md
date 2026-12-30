# 05_Coverage

| 目录/文件 | 说明 |
|---|---|
| `functional_coverage/` | `soc_func_cov.svh`（场景/中断覆盖组）、`soc_coverage_collector.svh`（订阅 monitor 采样所有 covergroup） |
| `protocol_coverage/` | `axi_cov.svh`、`apb_cov.svh` |
| `cross_coverage/` | `cross_cov.svh`（总线类型 × 方向 × 地址区域） |
| `coverage_plan.md` | 覆盖率计划与当前覆盖空洞分析 |
| `coverage_report/` | urg 生成的 HTML 报告（`dashboard.html`、`summary.txt`） |
