# 01_Lint_Report

存放 RTL Lint 报告（SpyGlass / VCS +lint / Verilator lint）。
- 入口脚本：`06_Tools_and_Scripts/lint/lint.sh`
- 当前状态：2026-12-31 已跑通一次 SpyGlass vO-2018.09-1 `lint/lint_rtl` 基线，报告
  `lint_rtl.rpt`（汇总 0 Fatal / 36 Errors / 2127 Warnings / 6 Infos）；一键入口
  `./06_Tools_and_Scripts/lint/lint.sh`（或 `make lint`），跑法与读报告见根目录
  `README.md` 的「Lint（SpyGlass）快速指南」。
- 需要关注的典型项：未驱动/未使用信号、位宽不匹配、锁存器推断、组合环路、
  多驱动、AXI/AHB/APB 接口协议 lint。
- 建议文件名：`lint_rtl_<date>.rpt`, `lint_summary.md`。
