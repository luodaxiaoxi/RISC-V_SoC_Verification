# 04_RDC_Report

存放复位域交叉（RDC）分析报告。
- 当前最小 SoC 只有单一外部复位，经 `clk_rst_gen` 异步置位/同步释放后驱动全局，
  RDC 风险低。
- 引入多复位（核复位、调试复位、上电复位）后使用 SpyGlass RDC / VC SpyGlass RDC。
- 参考：`06_Tools_and_Scripts/rdc/README.md`
