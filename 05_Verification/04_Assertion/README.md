# 04_Assertion

SVA 断言模块（在 `tb_top.sv` 实例化）：

| 目录 | 文件 | 检查内容 |
|---|---|---|
| `axi_assertion/` | `axi_protocol_assertions.sv` | AR/AW/W/B/R valid 保持及 payload 稳定、VALID 无 X |
| `apb_assertion/` | `apb_protocol_assertions.sv` | setup→access、penable→psel、地址/写数据稳定、控制/读数据无 X |
| `reset_assertion/` | `reset_assertions.sv` | 复位期间 timer_irq/xx_intc_vld 为 0；释放后 AXI VALID 已知 |
| `soc_assertion/` | `soc_assertions.sv` | xx_intc_vld[5:2]==timer_irq、其余位为 0；timer_irq[0] 最终触发 PLIC me_int |

断言失败通过 `uvm_error` 上报并计入 UVM_ERROR。
