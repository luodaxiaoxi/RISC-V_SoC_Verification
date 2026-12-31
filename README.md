# RISC-V_SoC_Verification — 最小 C910 SoC

基于 openc910 复用的最小可运行 SoC：
**C910 core + AXI ROM + AXI SRAM + AXI→AHB→APB + APB Timer (+ 完成记录 mailbox)**。
工程包含最小 Verilog testbench（`sim/`）和完整的 **UVM 1.2 验证环境**（`05_Verification/`），
VCS-MX O-2018.09-1 下可编译并跑通全部回归。Issue #2 的第三批（EV-06/07/08/09）已实现：
PS3 mailbox 完成协议、字节级存储器模型、周期级 Timer oracle/精确 RAL、配置感知 PLIC/IRQ 检查与
AXI↔APB bridge 关联检查。

## 目录

- [目录结构](#目录结构)
- [地址映射](#地址映射)
- [运行](#运行)
- [运行 UVM 验证环境（05_Verification）](#运行-uvm-验证环境05_verification)
- [Lint（SpyGlass）快速指南](#lintspyglass快速指南)
- [看波形（FSDB + Verdi）](#看波形fsdb--verdi)
- [固件自测内容（sw/test_min.c）](#固件自测内容swtest_minc)
- [说明 / 后续](#说明--后续)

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
│   ├── peripheral/   # timer.v（4 通道 APB 定时器，复用）、soc_mailbox.v（新增 PS3 完成记录 mailbox）
│   ├── interrupt/    # irq_concentrator.v（新增：timer_irq → xx_intc_vld[5:2]）
│   ├── crg/          # clk_rst_gen.v（新增：时钟/复位同步）
│   ├── dma/          # 预留（目前为空）
│   ├── low_power/    # 预留（目前为空）
│   └── soc_top/      # soc_top.v（最小 SoC 顶层）、soc_min.fl（RTL filelist）
├── 05_Verification/                    # UVM 1.2 验证工程
│   ├── 00_Verification_Plan/           # 验证计划/策略/环境规格
│   ├── 01_UVM_Environment/             # UVM 环境（common/agent/env/scoreboard/reference_model/virtual_sequencer/tb）
│   │                                   # 含 status_monitor、memory_model、timer_oracle、bridge_checker、精确 timer RAL
│   ├── 02_Sequence/                    # UVM sequences / virtual sequences
│   ├── 03_Testcase/                    # directed tests + env_selftest（7 个）+ ip_bench（4 个）
│   ├── 04_Assertion/                   # SVA 断言（axi/apb/reset/soc）
│   ├── 05_Coverage/                    # covergroups、覆盖率计划、urg 报告
│   ├── 06_Testplan/                    # 测试计划
│   └── 07_Test_Report/                 # 测试报告（smoke/regression 报告 + 模板）
├── 06_Tools_and_Scripts/               # 编译/仿真/回归/覆盖率/lint/formal/cdc/rdc/upf/python 脚本
├── 07_Regression_Result/               # 回归日志与汇总
├── 08_Analysis_and_Signoff/            # 分析签核模板（lint/formal/CDC/RDC/coverage/UPF/bug/waiver/final）
├── sim/              # tb_min.v + Makefile（最小 SoC 的简单 Verilog TB）
├── sw/               # 固件：test_min.c（scenario 0..6）、src/{crt0.s,core_init.h,core_lsu.s,linker.lcf}、Makefile
├── tools/            # Srec2vmem（.hex → .pat 转换）
├── SoC_Verification_Learning_Guide.md  # SoC 验证环境学习文档（中文）
└── Makefile          # 顶层入口：make fw/rtl/run/clean/uvm_compile/uvm_run/regress/cov
```

## 地址映射

| 地址范围 | 目标 | 说明 |
|---|---|---|
| `0x0000_0000 – 0x0003_ffff` | AXI ROM (`axi_rom128` + `f_spsram_32768x128`) | 256KB 窗口，复位入口 0x0（`pad_core0_rvba=0`） |
| `0x0004_0000 – 0x0fff_ffff` | AXI SRAM (`axi_slave128` + `f_spsram_large`) | 32MB RAM 模型；数据段 0x40000，栈 0xee000 |
| `0x1000_0000 – 0x1fff_ffff` | AXI→AHB→APB | APB PS2 接 timer；APB PS3 接完成记录 mailbox |
| `0x1001_1000 – 0x1001_1fff` | APB Timer (`timer.v`) | 4 通道（stride 0x14）：load 0x00/cur 0x04/ctrl 0x08/clear 0x0c/status 0x10；全局 summary 0xA0 / clear-all 0xA4 / raw 0xA8 |
| `0x1001_6000 – 0x1001_6fff` | APB PS3 Completion Mailbox (`soc_mailbox.v`) | +0x00 completion 写/读、+0x04 cfg、+0x08 seed；TB 后门配置 test_id/epoch/scenario/seed，固件退出/失败写入 32-bit 完成记录 |
| `0x2000_0000 – 0xff_ffff_ffff` | AXI error slave (`axi_err128`) | 非法地址返回错误响应 |
| `0xb000_0000` | C910 内部 APB（PLIC/CLINT） | 由 `common/soc_defs.vh` 的 `APB_BASE_ADDR` 定义 |

中断连接：`timer.timer_int[3:0]` → `irq_concentrator` → `cpu_sub_system_axi.xx_intc_vld[5:2]`
→ `pad_plic_int_vld[2..5]` → PLIC source ID **18..21**（`timer1` = source 18）。

完成协议：固件在 `main` 返回/crt0 `__exit` 或 `__fail` 时读取 mailbox cfg (`test_id, epoch, scenario, 0xA5`)
并向 `+0x00` 写入 `{magic=0xC, test_id[7:0], epoch[7:0], status(0x5A PASS/0xA5 FAIL), version=1}`；
UVM `soc_status_monitor` 观测 AXI 对该地址的写并校验格式/test_id/epoch/重复/冲突，旧的 WB magic 数据不再作为完成依据。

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
（当前 scenario 0 实测约 9985 cycles，约 1~2 秒；tb_min 同样通过 PS3 mailbox
completion 字 `0xc01015a1` 判定 PASS/FAIL，并支持 `+SW_SCENARIO/+SW_TEST_ID/+SW_SEED`）。

## 运行 UVM 验证环境（05_Verification）

```bash
cd /home/ICer/ic_prjs/RISC-V_SoC_Verification
./06_Tools_and_Scripts/check_env.sh          # 检查平台/工具版本/路径
make -C sw                                   # 固件 -> ELF + inst.pat + data.pat + firmware_manifest.json
make uvm_compile                             # manifest ensure_build；新鲜则跳过，否则编译 UVM 环境
make uvm_run TEST=soc_smoke_test SEED=1      # 跑单个测试（旧日志清理 + 唯一 run 目录 + result.json）
make regress SUITE=soc SEEDS=1               # 回归（smoke/module/soc/stress/env_selftest/ip_bench）
make cov                                     # urg 覆盖率报告 -> 05_Verification/05_Coverage/coverage_report
```

- 编译/运行工具说明、支持的工具版本与配置示例见 `06_Tools_and_Scripts/README.md` 和
  `06_Tools_and_Scripts/config/env.example.sh`。
- 每次测试运行会在 `05_Verification/work/runs/<run_id>/` 保存独立日志与 `result.json`
  （包含精确命令、build/firmware hash、seed、退出码与 UVM 计数）。
- 当前回归基线（单 seed 1，最新一次实测）：
  - `soc` 10/10 PASS：smoke、bus、memory、interrupt、**plic_sources（EV-09，scenario 6）**、
    reset、**error_response（EV-06/07，scenario 4）**、dma/power/stress（占位）；
  - `env_selftest` 7/7 PASS：env/protocol/completion/memory/timer-oracle/bridge selftest + fw_fail；
  - `ip_bench` 4/4 PASS：Timer APB、SRAM AXI、ROM AXI、bridge/subsystem bench。
  - DMA/power/stress 仍为占位用例，不能当作对应功能验证证据；完整要求/状态/PLIC 观测限制见
    `05_Verification/00_Verification_Plan/Verification_Requirements.md` 与 `Verification_Environment_Spec.md`。
- 新增检查器（EV-06..09）：
  - `soc_status_monitor`：PS3 mailbox 完成字格式/test_id/epoch/dup/conflict/FAIL 路径校验；
  - `soc_memory_model`：`.pat` 解析、valid-byte mask、AXI WSTRB/lane/SIZE/burst 地址、ERR SLVERR 策略；
  - `timer_reg_block` 精确 RAL + `soc_timer_oracle` 周期级 oracle + 扩展 Timer APB bench；
  - `irq_monitor` 输出 source/edge/time/epoch/PLIC 快照，基于被动 PLIC 探针配置感知检查
    enable/priority/threshold/pending/in-service/claim/complete，报告 claim/complete 事件并新增 `cg_plic`；
    移除了无条件固定窗口 PLIC SVA；
  - `soc_bridge_checker` 关联 AXI timer 窗口与 APB timer 事务（地址/方向/数据/lane/WSTRB/响应/epoch/计数），
    在 SoC env 与 bridge bench 中启用，并有故障注入 selftest；
  - 固件 `test_min.c` 新增运行期 scenario 5（FAIL 路径）、6（PLIC source 18..21 阈值/使能屏蔽、pending、
    优先级 claim/complete 顺序与解除屏蔽交付）；scenario 1 在 SRAM 写/读回环前后关闭/恢复 D-cache 以暴露真实 AXI 写。
- 覆盖率：功能覆盖模型已更新（含 `cg_plic`），旧 `coverage_report/` 为 8 测试基线；需要最新数字时请用
  `COV=1` 重跑回归 + `make cov`，不要把旧 63.64% 当作当前 closure 证据。
- 详细说明与学习路线见 `SoC_Verification_Learning_Guide.md`、`05_Verification/00_Verification_Plan/`、
  `05_Verification/07_Test_Report/`。

## Lint（SpyGlass）快速指南

环境：SpyGlass vO-2018.09-1，`sg_shell` 已在 `PATH` 中
（`SPYGLASS_HOME=/home/synopsys/spyglass/SPYGLASS2018.09-1/SPYGLASS_HOME`，license `27000@localhost`）。
### 如何跑

一键运行（脚本内部自动展开 filelist → 生成 TCL → 调用 `sg_shell`）：

```bash
cd /home/ICer/ic_prjs/RISC-V_SoC_Verification
make lint                      # 等价于 ./06_Tools_and_Scripts/lint/lint.sh
```

脚本 `06_Tools_and_Scripts/lint/lint.sh` 做的事：
1. 把 VCS 风格 filelist `04_RTL/soc_top/soc_min.fl`（含 `-f` / `+incdir+` / `${PROJECT_ROOT}`）
   递归展开成绝对路径列表——SpyGlass `read_file -type verilog` 不能直接解析 `.fl`，
   直接传会报 `STX_VE_481` 语法错误；
2. 生成 TCL，调用 `sg_shell` 跑 `lint/lint_rtl`（顶层 `soc_top`）；
3. 报告写到 `08_Analysis_and_Signoff/01_Lint_Report/lint_rtl.rpt`，
   日志在 `${WORK:-/tmp/sg_lint}/sg_lint.log`。

- 全量约 3 分钟（509 个 RTL 文件）。
- 偶发 SpyGlass 内部断言崩溃（`SG_ASSERT_FATAL ... SgMessageDB.cpp`）时，脚本会自动重试一次。
- 退出码：`0` = 无 Fatal/Error；`2` = 已生成报告但存在 Fatal/Error（当前基线即如此）；
  `1` = 工具/环境失败（无有效报告）。
- 可选环境变量：`TOP=`（顶层，默认 `soc_top`）、`FL=`（filelist）、`OUT=`（报告目录）、
  `WORK=`（工作目录，默认 `/tmp/sg_lint`）、`LINT_LARGE_BUS=1`（加 `set_option handle_large_bus yes`，
  处理 RAM 大总线 W123，会变慢）、`SG_SHELL=`（显式指定 sg_shell）。
- 出现 `Fatal`/`Error` 时需要先修复或登记 waiver，再谈 lint 通过。

### 怎么看报告

报告：`08_Analysis_and_Signoff/01_Lint_Report/lint_rtl.rpt`（SpyGlass `moresimple` 格式）。

- 头部：`Total Number of Generated Messages` / `Waived` / `Reported` / `Overlimit`。
- 分节按先读入后规则的顺序排列：
  1. `FATAL MESSAGES` — 语法/设计读入失败，必须先修；
  2. `BuiltIn -> RuleGroup=Blackbox Resolution` — 不可综合/黑盒模块（如行为级存储模型 `fpga_ram`/`ram`）；
  3. `BuiltIn -> RuleGroup=Design Read` — 顶层识别、elaboration 摘要等；
  4. `Non-BuiltIn -> Goal=lint/lint_rtl` — 正式的 lint 规则结果。
- 每行格式：`[ID] Rule Alias Severity File Line Wt Message`（`Alias` 可为空）。

常用统计命令：

```bash
RPT=08_Analysis_and_Signoff/01_Lint_Report/lint_rtl.rpt
grep -E '(^|[[:space:]])Fatal([[:space:]]{2,}|$)'   "$RPT"   # 只看 Fatal
grep -E '(^|[[:space:]])Error([[:space:]]{2,}|$)'   "$RPT"   # 只看 Error

# 按「严重级别 + 规则名」统计（降序）
python3 - "$RPT" <<'PY'
import re, sys, collections
c = collections.Counter()
for line in open(sys.argv[1], errors="ignore"):
    if line.startswith("["):
        t = re.split(r"\s{2,}", line.strip())
        for x in t[1:]:
            if x in ("Fatal", "Error", "Warning", "Info"):
                c[(x, t[1])] += 1
                break
for (sev, rule), n in c.most_common():
    print(f"{sev:7} {rule:24} {n}")
PY
```

当前基线（2026-12-31，509 files，`lint/lint_rtl`）：汇总 `0 Fatal / 36 Errors / 2127 Warnings / 6 Infos`。
其中 36 Errors 是分阶段统计（`Design Read` 13 与 `Blackbox Resolution` 13 是同一批 `ErrorAnalyzeBBox` 消息），
报告正文去重后共 23 条 Error 行：

| 级别 | 规则 | 数量 | 说明 |
|---|---|---|---|
| Error | ErrorAnalyzeBBox | 13 | `fpga_ram`/`ram` 行为级存储模型不可综合（SYNTH_5273），仿真模型，可 waiver |
| Error | W123 | 5 | `soc_mailbox.v` 的 `cfg_word/cfg_seed` 只读未赋值（TB backdoor 配置，属预期）；`ram.v`/`fpga_ram.v` 的 `mem[PortAAddr]` 总线过大 |
| Error | UndrivenInTerm-ML | 2 | `soc_mailbox.cfg_word[31:0]`、`cfg_seed[31:0]` 未驱动（同上） |
| Error | W415 | 1 | `cpu_sub_system_axi.v:367` `pad_plic_int_vld[39:32]` 被两个 assign 同时驱动，**待修**（应改为 `[143:40]`） |
| Error | InferLatch | 1 | `BUFGCE.v:31` 时钟门控单元锁存器（库单元行为） |
| Error | FlopClockConstant | 1 | `ct_had_sync_3flop.v:63` 触发器 CP 接常量 |
| Warning | NoFeedThrus-ML | 1512 | 组合直通（in→out）提示 |
| Warning | W528 / W240 | 290 / 287 | 赋值未读 / 输入端口未使用 |
| Warning | 其它 | 38 | W287b 24、FlopEConst 6、CheckDelayTimescale-ML 3、CMD_define02 2、FlopSRConst 1、NoAssignX-ML 1、W402b 1 |

- 处理原则：Fatal/Error 逐条确认——真实 RTL 问题就修（如 W415）；库单元/仿真模型/TB 驱动项在
  `08_Analysis_and_Signoff/08_Waiver_List/waiver_list.md` 登记 waiver；结论汇总到
  `08_Analysis_and_Signoff/01_Lint_Report/lint_summary.md`。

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

运行期从 mailbox 配置读取 `test_id/epoch/scenario/seed`，按 scenario 执行：

| Scenario | 内容 | 对应测试 |
|---|---|---|
| 0 | 完整流程：SRAM 回环 + Timer 轮询 + Timer 中断 | smoke / reset / stress / env_selftest |
| 1 | SRAM 回环（关闭 D-cache 使真实 AXI 写可见，含旧 WB magic 数据不被误判完成） | `soc_memory_test` |
| 2 | Timer 轮询（T1 load/ctrl/current/raw/clear） | `soc_bus_test` |
| 3 | Timer 中断 → PLIC source 18 → 机器外部中断处理校验 ID=18 | `soc_interrupt_test` |
| 4 | ERR 地址区 `0x2000_0000` load 期望 SLVERR，C910 异步 load bus-error 异常处理并恢复 | `soc_error_response_test` |
| 5 | 主动 FAIL 路径，验证完成 mailbox FAIL 记录及时结束且不判 PASS | `soc_fw_fail_test` |
| 6 | PLIC sources 18..21：threshold 屏蔽全部 pending、降低阈值后按优先级 21→20→19→18 claim/complete、enable 屏蔽 19/20 后解除屏蔽按 20→19 完成 | `soc_plic_sources_test` |

完成判定：通过时 `main` 返回 → crt0 `__exit` 向 PS3 mailbox `0x1001_6000+0x00` 写入 PASS 完成字并 park；
失败走 `__fail` 写入 FAIL 完成字并 park。UVM 由 `soc_status_monitor` 校验；
`sim/tb_min.v` 最小 Verilog TB 通过观测 PS3 mailbox 完成写（0xc01015a1 PASS 等）判定，
默认 scenario 0（见 `make run`）。

## 说明 / 后续

- `cpu_sub_system_axi.v` 在文件头 `include "soc_defs.vh"` 以提供 `APB_BASE_ADDR` 宏。
- `axi_interconnect128.v` 的 4 个地址窗口已在模块内按上表改好（s0 ROM / s1 SRAM / s2 APB / s3 ERR）。
- `axi_rom128.v` 由 `axi_slave128.v` 改写：RAM 换成 `f_spsram_32768x128`，写通路屏蔽（只读）。
- 固件测试默认单核（`cpu_sub_system_axi` 中 core1 复位固定为 0）；`dma/`、`low_power/` 预留未使用。
- 波形/调试：VCS 已带 `-debug_access -kdb -lca`，可用 Verdi 打开 `sim/work/simv_min.daidir`。
- Issue #2 状态：EV-00..10 已实现并回归通过（EV-10 为 IP benches）；EV-11 覆盖闭合/激活证据、
  EV-12 完整 manifest 门禁/CI、EV-13 教学文档核对、EV-14 签核/waiver 仍为后续工作。
- PLIC 观测限制：TB 仅被动探测 timer sources 18..21 的 hart0 M-mode pending/enable/active/priority/
  threshold/claim/complete；其余 PLIC 源/上下文/hart 与内部总线事务不在观测范围，详见
  `Verification_Environment_Spec.md` 第 6 节与 `Verification_Requirements.md` REQ-IRQ-004。
