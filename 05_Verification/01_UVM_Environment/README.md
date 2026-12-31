# 01_UVM_Environment

UVM 1.2 验证环境主体（编译入口 `soc_uvm.f`，测试平台 `tb/tb_top.sv`）。

| 目录 | 内容 |
|---|---|
| `common/` | `soc_defs.svh`（地址/mailbox/完成字/region 函数）、`soc_if.sv`（clk_rst/axi/apb/irq/ip_ctrl，irq_if 含 PLIC context 探针）、`soc_agent_cfgs.svh`、`soc_shared_state.svh`、`soc_uvm_pkg.sv` |
| `agent/` | `axi_agent/`（item/monitor/active driver，passive 用于 SoC）、`apb_agent/`（item/monitor/active driver）、`irq_agent/`（source/edge/time/epoch/metadata + config-aware PLIC 检查）、`reset_agent/`（driver/monitor/seq，epoch 广播）、`status_agent/status_monitor.svh`（PS3 mailbox 完成协议校验） |
| `env/` | `soc_env_cfg.svh`、`soc_env.svh`、`soc_base_test.svh`、`ral/timer_reg_block.svh`（EV-08 精确字段/reset/volatile）、`ral/apb_reg_adapter.svh` |
| `scoreboard/` | `soc_scoreboard.svh`（AXI/APB/IRQ + memory model + ERR policy + completion/PLIC 计数）、`soc_bridge_checker.svh`（AXI timer ↔ APB timer 关联检查） |
| `reference_model/` | `soc_ref_model.svh`（DPI-C helpers + timer shadow）、`soc_memory_model.svh`（字节/valid-mask/WSTRB/lane/burst/pat）、`soc_timer_oracle.svh`（周期级 Timer oracle）、`dpi/soc_dpi_model.c` |
| `virtual_sequencer/` | `soc_virtual_sequencer.svh`（reset_sqr + cfg/state 句柄） |
| `tb/` | `tb_top.sv`（DUT 实例、AXI/APB/IRQ/PLIC 探针、mailbox cfg/epoch 后门、固件加载、alt selftest 接口、IP bench harness、SVA、watchdog、run_test） |

编译：`06_Tools_and_Scripts/compile/compile.sh`（工作目录 `05_Verification/work/`）。
