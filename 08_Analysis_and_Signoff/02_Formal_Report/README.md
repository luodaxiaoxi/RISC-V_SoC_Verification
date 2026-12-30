# 02_Formal_Report

存放形式验证报告（JasperGold / VC Formal）。
- 参考：`06_Tools_and_Scripts/formal/README.md`
- 候选 formal 性质：
  - irq_concentrator 组合映射（xx_intc_vld[5:2] == timer_irq）
  - AXI interconnect 地址译码互斥性
  - APB 协议属性（setup→access、penable→psel）
  - timer 计数器/中断状态机性质
- 当前状态：未运行（工具未配置）。放入 `<tool>_report_<date>` 及总结文档。
