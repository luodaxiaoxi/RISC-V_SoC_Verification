# 03_CDC_Report

存放 CDC 分析报告（SpyGlass CDC）。
- 当前最小 SoC 为单时钟域（per_clk = pll_cpu_clk = i_pad_clk），无异步跨时钟域，
  CDC 风险可忽略；当引入低功耗 PMU 慢时钟 / JTAG 时钟域后需重新分析。
- 参考：`06_Tools_and_Scripts/cdc/README.md`
- 建议文件名：`cdc_report_<date>` 及 `cdc_waiver.md`。
