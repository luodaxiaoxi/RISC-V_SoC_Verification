# 01_UVM_Environment

UVM 1.2 验证环境主体（编译入口 `soc_uvm.f`，测试平台 `tb/tb_top.sv`）。

| 目录 | 内容 |
|---|---|
| `common/` | `soc_defs.svh`（地址/魔数/region 函数）、`soc_if.sv`（5 个接口）、`soc_shared_state.svh`（共享计数器/事件）、`soc_uvm_pkg.sv`（包，include 所有类） |
| `agent/` | `axi_agent/`（AXI item/monitor/agent，passive）、`apb_agent/`（APB item/monitor/agent，passive）、`irq_agent/`（IRQ item/monitor/agent）、`reset_agent/`（reset item/driver/agent/seq，active） |
| `env/` | `soc_env_cfg.svh`、`soc_env.svh`、`soc_base_test.svh`、`ral/`（timer_reg_block + apb_reg_adapter） |
| `scoreboard/` | `soc_scoreboard.svh`（AXI/APB/IRQ 检查 + check_phase） |
| `reference_model/` | `soc_ref_model.svh`（SV timer shadow + DPI-C helpers）、`dpi/soc_dpi_model.c` |
| `virtual_sequencer/` | `soc_virtual_sequencer.svh`（reset_sqr + cfg/state 句柄） |
| `tb/` | `tb_top.sv`（DUT 实例、接口探针、固件后门加载、SVA 实例化、run_test） |

编译：`06_Tools_and_Scripts/compile/compile.sh`（工作目录 `05_Verification/work/`）。
