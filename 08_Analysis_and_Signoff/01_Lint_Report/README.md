# 01_Lint_Report

存放 RTL Lint 报告（SpyGlass / VCS +lint / Verilator lint）。
- 入口脚本：`06_Tools_and_Scripts/lint/lint.sh`
- 当前状态：脚本与流程说明已就绪；本环境尚未完整跑 SpyGlass 工程（需 .prj/goal 配置）。
- 需要关注的典型项：未驱动/未使用信号、位宽不匹配、锁存器推断、组合环路、
  多驱动、AXI/AHB/APB 接口协议 lint。
- 建议文件名：`lint_rtl_<date>.rpt`, `lint_summary.md`。
