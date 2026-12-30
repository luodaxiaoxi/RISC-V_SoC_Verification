# RISC-V_SoC_Verification — 最小 C910 SoC

基于 openc910 复用的最小可运行 SoC：
**C910 core + AXI ROM + AXI SRAM + AXI→AHB→APB + APB Timer**，
附带一个最小 C 固件用例和 Verilog testbench，VCS 下可跑通（TEST PASS）。

## 目录结构

```
RISC-V_SoC_Verification/
├── 04_RTL/
│   ├── common/       # soc_defs.vh、wid_for_axi4.v、wid_entry.v（复用 openc910）
│   ├── cpu/          # C910 cluster RTL（gen_rtl/，来自 C910_RTL_FACTORY）
│   │                 # + cpu_sub_system_axi.v / rv_integration_platform.v（复用）
│   │                 # + c910_rtl.fl（改写路径后的 C910 文件列表）
│   ├── interconnect/ # axi_interconnect128.v（改地址窗口）、axi_fifo*.v、
│   │                 # axi_err128.v、ahb.v、err_gen.v
│   ├── bridge/       # axi2ahb.v、ahb2apb.v、apb_bridge.v（复用 openc910）
│   ├── memory/       # axi_rom128.v（新增只读 ROM 从设备）、axi_slave128.v（SRAM）、
│   │                 # f_spsram_large.v、f_spsram_32768x128.v、ram.v
│   ├── peripheral/   # timer.v（4 通道 APB 定时器，复用）
│   ├── interrupt/    # irq_concentrator.v（新增：timer_irq → xx_intc_vld[5:2]）
│   ├── crg/          # clk_rst_gen.v（新增：时钟/复位同步）
│   ├── dma/          # 预留（目前为空）
│   ├── low_power/    # 预留（目前为空）
│   └── soc_top/      # soc_top.v（最小 SoC 顶层）、soc_min.fl（RTL filelist）
├── 05_Verification/                    # UVM 1.2 验证工程
│   ├── 00_Verification_Plan/           # 验证计划/策略/环境规格
│   ├── 01_UVM_Environment/             # UVM 环境（common/agent/env/scoreboard/reference_model/virtual_sequencer/tb）
│   ├── 02_Sequence/                    # UVM sequences / virtual sequences
│   ├── 03_Testcase/                    # 8 个 UVM 测试（smoke/bus/memory/interrupt/reset/dma/power/stress）
│   ├── 04_Assertion/                   # SVA 断言（axi/apb/reset/soc）
│   ├── 05_Coverage/                    # covergroups、覆盖率计划、urg 报告
│   ├── 06_Testplan/                    # 测试计划
│   └── 07_Test_Report/                 # 测试报告（smoke/regression 报告 + 模板）
├── 06_Tools_and_Scripts/               # 编译/仿真/回归/覆盖率/lint/formal/cdc/rdc/upf/python 脚本
├── 07_Regression_Result/               # 回归日志与汇总
├── 08_Analysis_and_Signoff/            # 分析签核模板（lint/formal/CDC/RDC/coverage/UPF/bug/waiver/final）
├── sim/              # tb_min.v + Makefile（最小 SoC 的简单 Verilog TB）
├── sw/               # 固件：test_min.c、src/{crt0.s,core_init.h,core_lsu.s,linker.lcf}、Makefile
├── tools/            # Srec2vmem（.hex → .pat 转换）
├── SoC_Verification_Learning_Guide.md  # SoC 验证环境学习文档（中文）
└── Makefile          # 顶层入口：make fw/rtl/run/clean/uvm_compile/uvm_run/regress/cov
```

## 地址映射

| 地址范围 | 目标 | 说明 |
|---|---|---|
| `0x0000_0000 – 0x0003_ffff` | AXI ROM (`axi_rom128` + `f_spsram_32768x128`) | 256KB 窗口，复位入口 0x0（`pad_core0_rvba=0`） |
| `0x0004_0000 – 0x0fff_ffff` | AXI SRAM (`axi_slave128` + `f_spsram_large`) | 32MB RAM 模型；数据段 0x40000，栈 0xee000 |
| `0x1000_0000 – 0x1fff_ffff` | AXI→AHB→APB | 仅 APB PS2 窗口接 timer |
| `0x1001_1000 – 0x1001_1fff` | APB Timer (`timer.v`) | 4 通道；T1: load 0x00/cur 0x04/ctrl 0x08/clear 0x0c/status 0x10 |
| `0x2000_0000 – 0xff_ffff_ffff` | AXI error slave (`axi_err128`) | 非法地址返回错误响应 |
| `0xb000_0000` | C910 内部 APB（PLIC/CLINT） | 由 `common/soc_defs.vh` 的 `APB_BASE_ADDR` 定义 |

中断连接：`timer.timer_int[3:0]` → `irq_concentrator` → `cpu_sub_system_axi.xx_intc_vld[5:2]`
→ `pad_plic_int_vld[2..5]` → PLIC source ID **18..21**（`timer1` = source 18）。

## 运行

依赖：
- VCS-MX O-2018.09-1（`VCS_HOME=/home/synopsys/vcs-mx/O-2018.09-1`，license `27000@localhost`）
- RISC-V 工具链包装 `/home/ICer/c910_toolchain/bin`（Nuclei GCC + T-Head CSR 名替换）

```bash
cd /home/ICer/ic_prjs/RISC-V_SoC_Verification
make fw     # 编译 C 固件 -> sw/build/inst.pat, data.pat
make rtl    # VCS 编译 RTL + tb_min.v -> sim/work/simv_min（约 45s）
make run    # 以上两步 + 运行，结果写入 sim/work/run_case.report
make clean
```

`make run` 预期输出 `simulation finished successfully` 且 `run_case.report` 为 `TEST PASS`
（当前实测约 5200 cycles，约 1~2 秒）。

## 运行 UVM 验证环境（05_Verification）

```bash
cd /home/ICer/ic_prjs/RISC-V_SoC_Verification
make -C sw                                   # 固件 -> sw/build/inst.pat, data.pat
make uvm_compile                             # VCS 编译 UVM 环境 -> 05_Verification/work/simv_uvm
make uvm_run TEST=soc_smoke_test SEED=1      # 跑单个测试
make regress SUITE=soc SEEDS=1               # 回归（smoke/module/soc/stress）
make cov                                     # urg 覆盖率报告 -> 05_Verification/05_Coverage/coverage_report
```

当前结果：8/8 测试 PASS，UVM_ERROR=0，SVA 全过，功能覆盖率 63.64%（8 测试合并）。
详细说明与学习路线见 `SoC_Verification_Learning_Guide.md`、`05_Verification/00_Verification_Plan/`、
`05_Verification/07_Test_Report/`。

## 看波形（FSDB + Verdi）

```bash
cd /home/ICer/ic_prjs/RISC-V_SoC_Verification
make run DUMP=on        # 运行后生成 sim/work/wave.fsdb（约 4.5MB）
verdi -dbdir sim/work/simv_min.daidir -ssf sim/work/wave.fsdb &
```

- `DUMP=on` 时 `tb_min.v` 里的 `$fsdbDumpfile/$fsdbDumpvars(0, tb_min)` 会 dump 整个层次
  （编译已带 `-kdb -debug_access`，Verdi 能直接关联源码/RTL 层次）。
- 常用观察信号：
  - SoC 顶层 `tb_min.dut`：`biu_pad_*`（CPU AXI master）、`biu_pad_h*`（AHB）、
    `apb_xx_*` / `psel_s2` / `tim_apb_prdata`（APB 与 timer）、`timer_irq[3:0]`、`xx_intc_vld[39:0]`
  - CPU：`tb_min.dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top`
    （`x_ct_top_0.x_ct_core` 流水线；`x_plic_top` PLIC；`x_ct_ciu_top` 等）
  - 如果觉得 fsdb 太大，可把 `tb_min.v` 的 `$fsdbDumpvars(0, tb_min)` 改成只 dump 某个子树，
    例如 `$fsdbDumpvars(1, tb_min.dut)`。

## 固件自测内容（sw/test_min.c）

1. SRAM 读写回环：写/读 `0x0008_0000` 的 32-bit pattern
2. APB Timer 轮询：配置 T1 load/ctrl，确认计数器递减、raw interrupt 状态置位、读 clear 清除
3. Timer 中断链路：打补丁修改 `vector_table` 机器外部中断入口（index 27）→ 配 PLIC（source 18）
   → 开 `mstatus.MIE` + `mie.MEIE` → 等 timer1 中断进入 `timer1_irq_handler`，
   校验 claim 的 IRQ ID 为 18
4. 通过时从 `main` 正常返回，crt0 `__exit` 在写回数据上产生 magic `0x444333222`，
   tb_min 监测到后打印 PASS 并写 `run_case.report`；失败则走 `__fail`（`0x2382348720`）

## 说明 / 后续

- `cpu_sub_system_axi.v` 在文件头 `include "soc_defs.vh"` 以提供 `APB_BASE_ADDR` 宏。
- `axi_interconnect128.v` 的 4 个地址窗口已在模块内按上表改好（s0 ROM / s1 SRAM / s2 APB / s3 ERR）。
- `axi_rom128.v` 由 `axi_slave128.v` 改写：RAM 换成 `f_spsram_32768x128`，写通路屏蔽（只读）。
- 固件测试默认单核（`cpu_sub_system_axi` 中 core1 复位固定为 0）；`dma/`、`low_power/` 预留未使用。
- 波形/调试：VCS 已带 `-debug_access -kdb -lca`，可用 Verdi 打开 `sim/work/simv_min.daidir`。
