# 02_Sequence

UVM sequence 代码：

| 目录 | 文件 | 说明 |
|---|---|---|
| `soc_virtual_sequence/` | `soc_base_vseq.svh` | 基础虚序列：run_reset / wait_fw_done / wait_cycles |
| | `soc_smoke_vseq.svh` | reset → 等固件 PASS |
| | `soc_reset_vseq.svh` | 长复位 + 复位期间静默检查 + boot |
| | `soc_interrupt_vseq.svh` | reset → PASS → 校验 IRQ 计数 |
| `interrupt_sequence/` | `timer_irq_wait_seq.svh` | 等待 N 次 timer 中断（可复用同步序列） |
| `bus_sequence/` | `apb_timer_cfg_seq.svh` | APB 主动配置模板（当前 APB 被动，保留模板） |
| `memory_sequence/` | `sram_rw_seq.svh` | `sram_rw_axi_seq`（AXI 主动模板）+ `sram_check_vseq`（memory_test 用） |
| `dma_sequence/` | `dma_transfer_seq.svh` | DMA 占位模板（最小 SoC 无 DMA） |
