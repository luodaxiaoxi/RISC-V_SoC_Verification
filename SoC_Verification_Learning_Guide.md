# SoC 验证环境学习指南（以本项目的 minimal C910 SoC 为标本）

> 写给第一次接触 SoC 验证环境的读者。先讲“业界标准的 SoC 验证环境长什么样”，
> 再对照本项目的文件和代码，最后给出运行命令、扩展练习和学习路线。

---

## 1. 先建立全局观：验证环境到底是什么？

一个 SoC 验证环境 = **DUT（被测设计）** + **一套把 DUT 跑起来、施加激励、观察行为、
判断对错、统计覆盖率的自动化环境**。

```
            激励 (stimulus)                检查 (checking)
      ┌─────────────────────┐       ┌──────────────────────────┐
      │ 软件：C 固件/驱动     │       │ 固件自检 + mailbox 完成协议  │
      │ 硬件：UVM sequence    │       │ UVM monitor + scoreboard   │
      │ 总线模型/VIP/干扰注入 │       │ SVA 断言                   │
      └──────────┬──────────┘       │ 参考模型 / ISS 对比         │
                 ▼                  └────────────▲─────────────┘
        ┌──────────────────┐                     │
        │   DUT = soc_top   │─────────────────────┘
        │ CPU/总线/外设...   │
        └──────────────────┘
                 │
        覆盖率 (coverage) + 回归 (regression) + 签核 (signoff)
        （功能覆盖率、代码覆盖率、lint/formal/CDC/RDC/UPF、bug closure）
```

**验证环境不是“测试用例集合”**，而是一个分层的、可复用的框架：

| 层次 | 职责 | 业界常见实现 |
|---|---|---|
| DUT | 被测 RTL | Verilog/SV，本项目中 `04_RTL/soc_top/soc_top.v` |
| 验证 IP (VIP/Agent) | 某个接口协议的 driver/monitor/sequencer | 商用 VIP（Synopsys/Cadence）或自研 UVM agent |
| 激励层 | sequence / virtual sequence / C firmware | UVM sequences + C 测试程序（SoC 场景常见） |
| 检查层 | scoreboard / reference model / SVA | UVM scoreboard + 参考模型（SV/C/ISS）+ 断言 |
| 寄存器层 | 寄存器模型 | UVM RAL（uvm_reg_block / adapter / predictor） |
| 覆盖率 | covergroup / cover property / code coverage | covergroups + VCS/urg |
| 流程层 | 编译、仿真、回归、合并覆盖率 | Makefile / Python / Jenkins/GitLab CI |

---

## 2. 业界标准的 SoC 验证环境长什么样？

### 2.1 UVM 的分层架构（模块级通用结构）

```
uvm_test
 └── uvm_env
      ├── agents（每个接口一个 agent）
      │    ├── sequencer  ← sequence 发送 transaction item
      │    ├── driver     ← 把 item 驱动成引脚时序
      │    └── monitor    ← 把引脚时序采样成 item，发到 analysis_port
      ├── scoreboard     ← 收集 monitor 的 item，和参考模型比对
      ├── coverage       ← 采样 covergroup
      ├── virtual_sequencer  ← 协调多个 agent 的 sequence
      └── RAL (reg model + adapter + predictor)
uvm_sequence / virtual sequence
```

**关键术语（面试/工作高频）：**

| 术语 | 一句话理解 |
|---|---|
| `uvm_sequence_item` | 一次事务（一个 AXI 读写、一个 APB 读写、一次复位） |
| `uvm_sequencer` | sequence 与 driver 之间的仲裁/路由 |
| `uvm_driver` | 把 item 变成引脚上的时序 |
| `uvm_monitor` | 把引脚时序还原成 item，发到 analysis port（被动观察） |
| `uvm_agent` | 把同一接口的 sequencer/driver/monitor 打包；可分 active/passive |
| `uvm_scoreboard` | 比对“期望”与“实际”，报 uvm_error |
| `uvm_env` | 组装 agent/scoreboard/coverage/RAL |
| `uvm_test` | 顶层测试：配置 env、启动 virtual sequence、控制 objection |
| `virtual sequence` | 同时协调多个 agent 的 sequence（SoC 场景必需） |
| `RAL` | 寄存器抽象层：寄存器读写、mirror、预测；自动生成寄存器测试 |
| `SVA` | SystemVerilog Assertions，检查协议/时序属性，失败直接报错 |
| `covergroup` | 功能覆盖率模型，统计“哪些场景组合被跑到了” |
| `DPI-C` | SV 调 C / C 调 SV，通常用来接 C 参考模型、ISS、算法模型 |

### 2.2 SoC 级验证和模块级有什么不同？

1. **多接口、多协议**：本项目的 SoC 有 AXI（CPU BIU）、AHB（内部）、APB（外设）、
   IRQ、复位、JTAG 等，每个接口都有（或将来要有）对应 agent/监视器。
2. **CPU 是软件执行者**：真实 SoC 验证大量采用 **C 固件（bare-metal 或 Linux 驱动）**
   作为主激励，比如本项目的 `sw/test_min.c` 在 C910 上跑，触发 SRAM/APB/timer/PLIC。
   UVM 负责控制复位、监控总线、收集结果、补充硬件侧随机激励（如外部中断、DMA、VIP）。
3. **需要参考模型/ISS**：SoC 验证常用指令集模拟器或 C 模型作 golden，逐条或逐事务比对。
4. **场景复杂**：启动、中断、低功耗、调试、DMA、总线错误、多核一致性等，都需要
   virtual sequence 统一编排。
5. **流程重**：回归（多 seed）、覆盖率合并/closure、lint/formal/CDC/RDC/UPF、
   bug closure、signoff 报告，都是 SoC 验证的日常。

### 2.3 标准的验证流程（业界 Project Flow）

```
Verification Plan → Environment Spec → UVM Env Build → Directed Tests →
Random/Stress Tests → Regression → Coverage Closure → Signoff Reports
        ↑                                                          │
        └──────────────── Bug/Issue 回归 ←──────────────────────────┘
```

对应到本项目的目录（也对应业界通常的目录习惯）：

| 业界阶段 | 本项目目录 |
|---|---|
| 验证计划/策略/环境规格 | `05_Verification/00_Verification_Plan/` |
| UVM 环境（agent/env/scoreboard/ref/ral） | `05_Verification/01_UVM_Environment/` |
| 激励序列 | `05_Verification/02_Sequence/` |
| 测试用例 | `05_Verification/03_Testcase/` |
| 断言 | `05_Verification/04_Assertion/` |
| 覆盖率模型与报告 | `05_Verification/05_Coverage/` |
| 测试计划/测试报告 | `05_Verification/06_Testplan/`、`07_Test_Report/` |
| 工具与自动化脚本 | `06_Tools_and_Scripts/` |
| 回归结果 | `07_Regression_Result/` |
| 分析与签核（lint/formal/CDC/RDC/coverage/UPF/bug/waiver/最终报告） | `08_Analysis_and_Signoff/` |

---

## 3. 本项目的验证环境全景

### 3.1 架构图

```
                     tb_top.sv
  ┌─────────────────────────────────────────────────────────────────────┐
  │  clk_rst_if ── clk/rst ──► soc_top (dut)                            │
  │                                                                     │
  │  axi_if   ◄── 层次化探针 ── dut.biu_pad_* (CPU BIU AXI master)        │
  │  apb_if   ◄── 层次化探针 ── dut.psel_s2 / apb_xx_* / tim_apb_prdata  │
  │  irq_if   ◄── 层次化探针 ── timer_irq / xx_intc_vld / plic_me_int    │
  │               + PLIC context 探针 (pending/enable/active/prio/thresh/│
  │                 claim/complete, source 18..21)                       │
  │  completion: 固件写 APB PS3 mailbox (0x1001_6000)，status_monitor 观测 │
  │                                                                     │
  │  固件后门加载: inst.pat → ROM 模型, data.pat → SRAM 模型              │
  │  SVA 实例: axi_protocol_assertions / apb_protocol_assertions / ...   │
  └─────────────────────────────────────────────────────────────────────┘
                 │ uvm_config_db (clk_rst/axi/apb/irq + IP bench VIFs)
                 ▼
  ┌─────────────────────────────────────────────────────────────────────┐
  │  soc_env                                                             │
  │   ├─ axi_agent (passive monitor)   ──► analysis_port ─┐             │
  │   ├─ apb_agent (passive monitor)   ──► analysis_port ─┼─► scoreboard│
  │   ├─ irq_agent (passive monitor)   ──► analysis_port ─┤    coverage │
  │   ├─ reset_agent (active driver)                       │    RAL pred.│
  │   ├─ status_monitor (mailbox 完成协议) / bridge_checker │             │
  │   ├─ timer_reg_block (精确 RAL) + passive predictor     │             │
  │   ├─ reference_model: mem_model / timer_oracle / DPI    │             │
  │   ├─ soc_virtual_sequencer (reset_sqr + cfg/state)     │             │
  │   └─ soc_coverage_collector (covergroups)              │             │
  └─────────────────────────────────────────────────────────────────────┘
                 ▲
                 │
  soc_base_test ──► virtual sequence (soc_smoke_vseq / soc_interrupt_vseq / ...)
```

### 3.2 一次 `soc_smoke_test` 的完整生命周期

1. **t=0（build/connect）**
   - `tb_top` 实例化 `soc_top`、`clk_rst_if/axi_if/apb_if/irq_if/ip_ctrl_if`（另有 alt selftest 接口；`status_if` 仅为历史定义未使用）和 4 类 SVA 模块；
   - `tb_top` 的 initial 块把 `inst.pat` 加载进 ROM 模型、`data.pat` 加载进 SRAM 模型，并后门配置 PS3 mailbox `cfg_word/cfg_seed`；
   - `uvm_config_db::set` 注册各 virtual interface；`run_test()` 启动 UVM。
2. **build_phase**（自顶向下）
   - `soc_smoke_test` 创建 `cfg`（取 vif，设置 expectation 标志），创建 `soc_env`；
   - `soc_env` 创建 4 个 agent、scoreboard、coverage collector、ref_model、RAL、predictor、vsqr；
   - agent 的 monitor/driver 从 `config_db` 拿 virtual interface。
3. **connect_phase**
   - monitor 的 analysis_port 连接到 scoreboard / coverage / RAL predictor；
   - `vsqr.cfg`、`vsqr.reset_sqr` 赋值。
4. **run_phase**
   - `soc_base_test` raise objection，启动 `soc_smoke_vseq`；
   - `soc_smoke_vseq` 在 `reset_sqr` 上启动 `soc_reset_seq` → `reset_driver` 拉低 `rst_n` 20 个周期再释放；
   - C910 从 ROM 0x0 开始执行 `crt0.s`，跳到 `main()`（`sw/test_min.c`）：
     1) 从 mailbox cfg 读取 test_id/epoch/scenario/seed（`tb_top` 后门配置）；
     2) 按 scenario 执行（0 完整：SRAM 回环 + timer 轮询 + timer 中断；1 存储器；2 timer 轮询；
        3 timer IRQ；4 ERR 区 load 期望 SLVERR + 异常恢复；5 主动 FAIL；6 PLIC 18..21 全源测试；
        7 基于 SW_SEED 的真实随机字节/半字/字/双字 SRAM 与 4 通道 Timer 配置/轮询/清除/延迟）；
     3) 正常返回时 crt0 `__exit` 向 PS3 mailbox `0x1001_6000+0x00` 写 32-bit PASS 完成字并 park；
        失败走 `__fail` 写 FAIL 完成字并 park（旧 WB magic 不再作为完成依据）；
   - 同时 monitor 一直在采样：
     - **axi_monitor**：按 ID 队列组装 `axi_item`（含 W-before-AW 缓冲）发到 scoreboard/coverage/bridge checker；
     - **apb_monitor**：SETUP/ACCESS 组装 `apb_item` 发到 scoreboard/RAL predictor/coverage/bridge checker；
     - **irq_monitor**：输出 source/edge/time/epoch/PLIC 快照；基于 PLIC 探针做配置感知检查并上报 claim/complete；
     - **status_monitor**：观测 mailbox AXI 写，校验格式/test_id/epoch/重复/冲突；
   - `soc_smoke_vseq::wait_fw_done` 等待 `state.fw_done`（由 status_monitor 置位），校验 PASS/FAIL；
   - base_test 有界 drain（pending 清零保持静默窗口）后 drop objection。
5. **check_phase**
   - `soc_scoreboard` 检查 expectation：地址/响应策略（含 ERR SLVERR）、APB/timer、IRQ/PLIC 计数、memory model、固件完成；
   - `soc_coverage_collector` 采样场景级 covergroup；
   - 打印 `[SB_SUMMARY]`。
6. **report_phase**
   - base_test 打印 `[RAL]` mirror（验证 passive RAL predictor 生效）。
7. **结束**：UVM 报告 `UVM_ERROR : 0`。

> **完成协议现状（EV-06 已实现）**：不再采样 C910 WB 数据魔数。固件退出/失败时向 APB PS3
> mailbox `0x1001_6000+0x00` 写入 `{magic, test_id, epoch, status, version}`；
> `soc_status_monitor` 校验格式/test_id/epoch/重复/冲突，旧 WB magic 普通数据不会结束仿真。
> 相关要求见 `Verification_Requirements.md` REQ-COMP-001..004。
>
> **AXI 顺序**：单 master 不能推出总线全局 in-order；AXI monitor 按 RID/BID 管理队列，
> 同 ID 保序、跨 ID 允许合法反序返回；同一 ID 复用时旧响应仍靠无请求响应检查和独立数据
> oracle 约束，存在可观测性限制（REQ-AXI-007 / EV-05）。

### 3.3 各组件在本项目中的实现（文件对照）

| UVM 概念 | 本项目文件 | 说明 |
|---|---|---|
| item | `agent/axi_agent/axi_item.svh`、`agent/apb_agent/apb_item.svh`、`agent/irq_agent/irq_item.svh`、`agent/reset_agent/reset_item.svh` | 分别表示 AXI/APB/IRQ 事件/复位请求 |
| monitor | `axi_monitor.svh`、`apb_monitor.svh`、`irq_monitor.svh` | 采样 `mon_cb` clocking block，组装成 item 发 analysis_port |
| driver | `agent/reset_agent/reset_driver.svh`；IP bench `axi_driver.svh`/`apb_driver.svh` | SoC 中仅 reset driver 为 active，总线由 CPU 固件驱动；active AXI/APB driver 只在独立 IP benches 中且要求 `allow_active=1` |
| agent | `*_agent.svh` | 打包 monitor/driver/sequencer |
| sequencer | `virtual_sequencer/soc_virtual_sequencer.svh`、`reset_agent` 内 `uvm_sequencer#(reset_item)` | 虚序列通过 vsqr 访问 reset sequencer 和 cfg/state |
| sequence | `02_Sequence/...` | 复位/等待固件/中断等待/模板序列 |
| scoreboard / checker | `scoreboard/soc_scoreboard.svh`、`soc_bridge_checker.svh`、`agent/status_agent/status_monitor.svh` | AXI 区域/响应策略、APB 地址/回读、内存模型 `SB_MEM`、IRQ/PLIC 计数、AXI↔APB 关联、mailbox 完成协议、expectation 检查 |
| reference model | `reference_model/soc_ref_model.svh`、`soc_memory_model.svh`、`soc_timer_oracle.svh`、`dpi/soc_dpi_model.c` | 字节存储器模型（valid byte mask/WSTRB/lane/burst/pat）、周期级 Timer oracle、DPI-C 区域译码/PLIC ID 映射；不是 CPU ISS |
| RAL | `env/ral/timer_reg_block.svh` + `apb_reg_adapter.svh` | 精确 4 通道 Timer RAL（RO/RW/reset/volatile），passive predictor 更新 mirror；仅表示寄存器观测副本，不替代独立功能检查 |
| coverage | `05_Coverage/**` | AXI/APB/交叉/功能/PLIC/reset covergroup + collector；`merge_coverage.py` 只合并兼容且 PASS 的 DUT runs；`assertion_activation.md` 记录 SVA attempts/real successes |
| assertions | `04_Assertion/**` | AXI/APB/reset/SoC SVA 模块（tb_top 实例化） |
| env | `env/soc_env.svh`、`env/soc_env_cfg.svh` | 组装所有组件；cfg 控制检查开关 |
| test | `03_Testcase/**`、`env/soc_base_test.svh` | 7 个 directed（smoke/bus/memory/interrupt/plic_sources/reset/error）+ 1 真实随机 nightly（stress）+ 7 个 env_selftest + 4 个 ip_bench + 2 个 NOT_IMPLEMENTED 占位（DMA/power） |
| tb top | `tb/tb_top.sv` | DUT、接口、探针、固件加载、SVA 实例化、config_db、run_test |

### 3.4 RAL prediction、reference model、scoreboard、ISS 的区别

| 概念 | 在本项目中的角色 | 不能替代什么 |
|---|---|---|
| RAL + predictor | 跟踪 APB 观测到的 Timer 寄存器访问，维护 mirror；`get_mirrored_value()` 只是观测副本 | 不能证明计数器行为、clear 副作用、中断或数据通路正确；打印 mirror 不是独立检查 |
| reference model / oracle | 由规范/设计契约独立推导 expected（`soc_memory_model`、`soc_timer_oracle`、Timer shadow、DPI-C 地址/PLIC helper） | DPI-C 地址/PLIC helper 只是查表函数，不是 CPU ISS；oracle 需要与 DUT 激励/采样对齐 |
| scoreboard / monitor checker | 将 monitor 事务与 expected 比较、检查协议/完成/pending/关联关系并报 UVM_ERROR | 活动计数/`UVM_ERROR=0` 单独不能证明功能覆盖或数据正确 |
| ISS / 指令级 golden | 逐条比对 retire/寄存器/内存的完整 CPU 模型（本项目未集成） | 本项目只做最小 SoC 集成验证，不宣称完成 CPU ISA 验证或签核 |

**UVM RAL API 时序**：`write()/read()/mirror()` 是 task，只能放在 `run_phase`/sequence 中；
`report_phase`/`check_phase` 是 function，只能调用 `get_mirrored_value()` 等零时间操作，
且主动 `mirror(UVM_CHECK)` 需要有效前门访问路径（如独立 IP bench 的 active APB master）。

### 3.5 本项目的“C + UVM”双激励思想

- **C 固件**（`sw/test_min.c`）是 SoC 场景的主激励：它真正让 CPU 去读写 ROM/SRAM/APB、
  配置 timer/PLIC、进入中断处理。优点是贴近真实软件行为，能端到端验证集成。
- **UVM 层**负责：
  - 复位控制（active reset agent）
  - 被动协议监视与检查（AXI/APB/IRQ monitor + scoreboard）
  - 断言（SVA）
  - 覆盖率
  - 寄存器模型追踪（RAL predictor）
  - DPI-C 参考模型/辅助函数
  - 通过 virtual sequence 等待、同步、做场景级判定
- 这也是业界 SoC 验证最常见的一种组合：**软件驱动 + UVM 环境监控/检查/覆盖率**。

---

## 4. 怎么跑起来

```bash
cd /home/ICer/ic_prjs/RISC-V_SoC_Verification

# 0) 环境检查（可选配置文件 06_Tools_and_Scripts/config/env.sh）
./06_Tools_and_Scripts/check_env.sh

# 固件（修改 sw/test_min.c 后 make 会自动重建；生成
# test_min.elf / inst.pat / data.pat / firmware_manifest.json 一组产物）
make -C sw

# 1) 编译 UVM 环境（默认 ensure：build manifest 新鲜则跳过，第一次约 50~70s）
./06_Tools_and_Scripts/compile/compile.sh
#    强制重编： ./06_Tools_and_Scripts/compile/compile.sh force
#    清理重编： ./06_Tools_and_Scripts/compile/compile.sh clean
#    如需代码覆盖率： COV=1 ./06_Tools_and_Scripts/compile/compile.sh force

# 2) 跑单个测试（第 2 参数 seed，第 3 参数 1= dump FSDB）
#    默认 ensure firmware + build，旧日志先清理，结果写入唯一
#    05_Verification/work/runs/<run_id>/{log,result.json}
./06_Tools_and_Scripts/simulation/run_test.sh soc_smoke_test 1
./06_Tools_and_Scripts/simulation/run_test.sh soc_smoke_test 1 1
verdi -dbdir 05_Verification/work/simv_uvm.daidir -ssf 05_Verification/work/wave.fsdb &

# 3) 回归
python3 06_Tools_and_Scripts/regression/regress.py --suite soc --seeds 1
python3 06_Tools_and_Scripts/regression/regress.py --suite smoke --seeds 1,2,3

# 4) 覆盖率报告
./06_Tools_and_Scripts/coverage/gen_coverage_report.sh
# 打开 05_Verification/05_Coverage/coverage_report/dashboard.html

# 5) 日志解析（python 工具示例）
python3 06_Tools_and_Scripts/python/parse_logs.py 07_Regression_Result/soc_regression/
```

当前实测结果（Issue #2 第四批 EV-11..14 基线）：`tooling_selftest` 1/1（27 fixtures）、
`env_selftest` 7/7、`ip_directed` 4/4、`soc_smoke` 1/1、`soc_directed` 6/6、
`nightly_random` 3/3 PASS；DMA/power 在 manifest 中为 NOT_IMPLEMENTED（不当作 PASS 证据）。
`COV=1` 合并 14 eligible runs：GROUP 94.05%、ASSERT 59.21%，SVA DUT 58 条中 44 active、
14 vacuous（AXI stall 激活待补齐）、0 failed；详见 `coverage_merge_manifest.json`、
`assertion_activation.md`、`requirements_traceability.md`。
分层回归命令：`--suite tooling_selftest/env_selftest/ip_directed/soc_smoke/soc_directed/nightly_random`；
CI：`./06_Tools_and_Scripts/ci/run_ci.sh [tooling|smoke|directed|nightly|all]`。要求契约、已完成项与 PLIC 观测限制见
`05_Verification/00_Verification_Plan/Verification_Requirements.md` 与 `Verification_Environment_Spec.md`。
这里“已实现/已编译/已执行/已覆盖/已签核”是不同证据等级，不能互相替代。

---

## 5. 建议的代码阅读顺序（由浅入深）

1. `05_Verification/00_Verification_Plan/SoC_Verification_Plan.md`、`Verification_Strategy.md`、
   `Verification_Requirements.md`、`Verification_Environment_Spec.md` —— 先知道要验证什么、
   协议/范围契约是什么、环境长什么样、当前还有哪些实现缺口。
2. `05_Verification/01_UVM_Environment/tb/tb_top.sv` —— 顶层怎么连 DUT/接口/断言/固件加载。
3. `01_UVM_Environment/common/soc_if.sv` —— 5 个接口的信号定义，理解 AXI/APB/IRQ/status。
4. `01_UVM_Environment/common/soc_defs.svh`、`soc_env_cfg.svh` —— 地址映射、检查开关。
5. `01_UVM_Environment/agent/axi_agent/axi_item.svh` → `axi_monitor.svh` → `axi_agent.svh`
   —— 先学一个完整的 monitor agent 模板；再对照 `apb_agent`、`irq_agent`、`reset_agent`。
6. `01_UVM_Environment/scoreboard/soc_scoreboard.svh` —— 理解 write_axi/write_apb/write_irq
   和 check_phase 的检查逻辑。
7. `01_UVM_Environment/env/soc_env.svh` → `soc_base_test.svh` —— 环境组装与测试基类。
8. `02_Sequence/soc_virtual_sequence/soc_base_vseq.svh` → `soc_smoke_vseq.svh` —— 虚序列。
9. `03_Testcase/**/*.svh` —— 各测试如何通过 configure_cfg/create_vseq 复用基类。
10. `01_UVM_Environment/env/ral/*.svh` + `reference_model/*` —— RAL 与参考模型。
11. `04_Assertion/**/*.sv` —— SVA 断言写法。
12. `05_Coverage/**/*.svh` —— covergroup 写法。
13. `06_Tools_and_Scripts/**` + `07_Regression_Result/` + `08_Analysis_and_Signoff/` —— 流程与签核。

---

## 6. 动手练习（推荐按顺序做）

> 状态说明：本项目的练习示例需区分 **已实现**（代码存在）、**已编译**（VCS 编译通过）、
> **已执行**（回归实际运行）、**已覆盖**（coverage bin 命中）、**已签核**（有审查证据/waiver）。
> 下面每个练习均给出前置条件、代码入口、正常预期、错误注入预期与观察信号。
> 当前所有自带练习基线均已编译并执行；新增/修改练习需自行重新编译和回归。

### 练习 1：加一个测试 / 改 expectation
- **前置条件**：已跑通 `compile.sh` 与 `run_test.sh soc_smoke_test 1`；熟悉 `soc_base_test`。
- **代码入口**：`05_Verification/03_Testcase/**`、`common/soc_uvm_pkg.sv`、`test_manifest.json`。
- **任务**：复制 `soc_smoke_test` 为 `soc_smoke2_test`，在 `configure_cfg()` 里加
  `cfg.expect_apb_activity=1; cfg.expect_timer_ops=1;`，include 到 package 并加入 manifest/suite。
- **正常预期**：`run_test.sh soc_smoke2_test 1` PASS，日志 `[SB_SUMMARY]` 显示 APB/timer ops 非零。
- **错误注入预期**：把 `expect_timer_ops=1` 但场景改为不访问 Timer（scenario1），scoreboard 报
  `[SB_CHK] Expected timer register accesses...` 并 FAIL。
- **观察信号**：`05_Verification/work/logs/soc_smoke2_test_seed1.log`、`result.json` 的 `checks`/`status`。

### 练习 2：加一个 SVA
- **前置条件**：理解 `tb_top` SVA 实例化和 `soc_assertions.sv` 的固定映射断言。
- **代码入口**：`05_Verification/04_Assertion/soc_assertion/soc_assertions.sv`、`tb/tb_top.sv`。
- **任务**：增加一个带明确前提的断言（例如只在某信号被驱动且 `rst_n` 有效时检查），并给它配套
  `cover property` 或 VCS `-cm assert` 验证。
- **正常预期**：合法流量下 0 failure；`urg` 的 `asserts.txt` 中 `ATTEMPTS/REAL SUCCESSES` 非零。
- **错误注入预期**：在 `soc_protocol_selftest` 或临时 force 下违反前提，预期对应 report ID 报错；
  零 failure 但 `REAL SUCCESSES=0` 不能算激活证据。
- **观察信号**：`assertion_activation.md`、`coverage_report/asserts.txt`、失败时的 UVM/SVA 日志。

### 练习 3：加一个 coverpoint
- **前置条件**：会运行 `COV=1 ./compile.sh force` 并用 `merge_coverage.py` 合并。
- **代码入口**：`05_Verification/05_Coverage/protocol_coverage/axi_cov.svh` 或 `apb_cov.svh`。
- **任务**：增加一个有明确需求来源的 coverpoint/bin（避免无意义的不可达 bin），并在激励中覆盖它。
- **正常预期**：重新编译/回归/合并后该 bin 被命中，`groups.txt` 中对应 coverpoint 比例上升。
- **错误注入预期**：移除对应激励后该 bin 变 Uncovered，`coverage_closure_summary.md` 记录原因/后续用例。
- **观察信号**：`05_Verification/05_Coverage/coverage_report/groups.txt`、`grpinfo.txt`、`coverage_merge_manifest.json`。

### 练习 4：写一个负向用例（已实现，可扩展）
- **前置条件**：已了解 AXI `axi_err128` 返回 SLVERR（2'b10）的 expected-response policy。
- **代码入口**：`sw/test_min.c` scenario 4、`03_Testcase/bus_test/soc_error_response_test.svh`、
  `scoreboard/soc_scoreboard.svh` 的 `allow_err_region/expect_err_slverr`。
- **正常预期**：ERR 区 load 触发 SLVERR，C910 异步 load bus-error 异常被处理，固件 PASS；
  `[SB_SUMMARY]` 中 `err=1` 且无 `SB_AXI` 错误。
- **错误注入预期**：临时让 scoreboard 期望 OKAY，或让 `axi_err128` 返回 OKAY，应报
  `[SB_AXI]/[SB_CHK]` FAIL；这正用于验证“负向功能用例自身 PASS”。
- **观察信号**：`soc_error_response_test_seed1.log`、AXI 事务 `err` 计数、固件完成字 `status=PASS`。

### 练习 5：C 固件 + UVM 联动
- **前置条件**：理解 mailbox cfg/scenario/seed 与 firmware interrupt handler 的约束。
- **代码入口**：`sw/test_min.c` scenario 0/6/7、`soc_plic_sources_test.svh`、`irq_monitor.svh`。
- **任务**：在 scenario 中让指定 timer 通道/掩码/PLIC source 产生中断，并在 test 中检查。
- **正常预期**：`irq_monitor` 输出 source/edge/epoch 与 PLIC claim/complete；scoreboard 的
  `plic_claim_cnt/plic_complete_cnt` 非零；`cg_irq/cg_plic` 命中。
- **错误注入预期**：PLIC 未 enable 或 threshold 太高时不应出现 `plic_me_int`；若误报会触发
  `[IRQ_MON_PLIC_CFG]`/scoreboard expectation 失败。
- **观察信号**：`SB_IRQ/IRQ_MON` 日志、`cg_plic` 覆盖、`result.json`。

### 练习 6：RAL 进阶（task/function 与独立检查）
- **前置条件**：已理解 `timer_reg_block` 为被动 predictor 模型；SoC 无第二个 APB master。
- **代码入口**：`env/ral/timer_reg_block.svh`、`ip_bench/soc_timer_apb_bench_test.svh`。
- **正常预期**：APB 观测流量更新 mirror；`report_phase` 只能零时间调用
  `get_mirrored_value()` 打印；主动 `mirror(status, UVM_CHECK, UVM_FRONTDOOR)` 只能在 run/sequence
  且存在有效前门访问路径（如独立 Timer IP bench）时调用。
- **错误注入预期**：在 function 类型的 `report_phase` 中调用 task `mirror()` 会编译/运行时序错误；
  修改 RAL reset/字段与 RTL 不一致会导致 bench readback/ mirror 检查失败。
- **观察信号**：编译错误信息、`[RAL]` 日志、Timer bench 的 load/ctrl/current/status 检查。

### 练习 7：独立 active IP bench（已实现）
- **前置条件**：理解总线唯一驱动原则：SoC 中由 CPU/桥驱动，active driver 只允许独立 bench。
- **代码入口**：`03_Testcase/ip_bench/*`、`tb/bridge_bench_harness.sv`、`axi_driver.svh`/`apb_driver.svh`、
  `soc_bridge_checker.svh`。
- **正常预期**：`regress.py --suite ip_directed` 4/4 PASS；SRAM bench 覆盖部分 WSTRB/narrow/边界，
  bridge bench 显示 `BRG_SUMMARY matched=4 mismatches=0`。
- **错误注入预期**：运行 `soc_bridge_selftest`/`soc_memory_selftest` 验证合成地址/数据/lane/WSTRB/
  响应/计数故障被 `BRG_*`/`SB_MEM` 检出；不得靠关闭 checker 通过。
- **观察信号**：`soc_sram_axi_bench_test_seed1.log`、`BRG_SUMMARY`、`soc_bridge_selftest` 日志。

### 练习 8：看波形定位问题
- **前置条件**：VCS `-debug_access -kdb` 已编译，安装 Verdi。
- **代码入口**：`run_test.sh soc_reset_test 1 1`（dump=1）生成 `wave.fsdb`。
- **观察信号**：`tb_top.dut.timer_irq`、`xx_intc_vld`、`plic_core0_me_int`、PLIC probe
  `plic_src_pending/enable/active/prio/threshold/claim/complete`、`status_if` 已不再使用、
  mailbox APB PS3 写事务；观察 `soc_reset_test` 中 epoch 1→2 时在途事务取消与重新完成。
- **正常预期**：中复位后有 `SB_RST` epoch=2，最终 mailbox 完成字 test_id/epoch 匹配；
  `BRG_SUMMARY` 无残留 pending。
- **错误注入预期**：若移除/错接 PLIC 探针或把 reset driver 改回 posedge 驱动，会出现时序竞争、
  `RST_MON`/`IRQ_MON` 或 scoreboard pending 失败，须按日志定位。

## 7. 本项目简化了什么 & 真实工业环境是什么样

| 方面 | 本项目（学习用最小环境） | 真实工业 SoC 验证环境 |
|---|---|---|
| 总线 VIP | 自研 passive monitor；无 driver | 商用 VIP（Synopsys VC VIP / Cadence）支持 AXI/AHB/APB/UART/SPI 等，带 driver/monitor/checker/coverage |
| CPU 激励 | 裸机 C 固件 + 后门加载 `.pat` | 固件通过 JTAG/DMA/ROM 加载；可能跑 Linux + 驱动；有 SoC 启动流程 |
| 参考模型 | SV timer shadow + DPI-C 辅助函数 | ISS（Spike/QEMU/自研 C 模型）逐条比对 retire trace；外设 C/C++ 模型 |
| RAL | timer 4 通道手工建模，passive predictor | 自动生成（IP-XACT/ralgen），含 backdoor、多 map、多域 |
| 断言 | 4 个 SVA 模块、基础协议检查 | 完整协议 SVA、bind 到 VIP、断言覆盖率、formal 复用 |
| 覆盖率 | 功能 covergroup + 可选 VCS code coverage | 功能 + 代码 + 断言 + 跨模块覆盖率，urg 合并，coverage closure plan |
| 回归 | Python 脚本、本地 VCS | Jenkins/GitLab CI + LSF/SGE 集群，多 seed、失败自动重跑、邮件/看板 |
| 分析签核 | Lint/Formal/CDC/RDC/UPF 目录与文档就绪 | SpyGlass lint/CDC/RDC、JasperGold/VC Formal、UPF/VCS NLP、低功耗仿真、门级仿真、功耗分析 |
| 加速 | 纯 RTL 仿真（100MHz 行为仿真） | Emulation（Palladium/Zebu）、FPGA 原型、Virtual Prototype |
| 检查规模 | 7 个 directed + 7 个 selftest + 4 个 IP bench + nightly 3 seeds；smoke ~10k cycles | 数百 test、百万~十亿 cycle、多子系统并行 |

**重要认知**：真实项目里这些是逐步搭起来的；本项目的 plan → env → sequences →
tests → assertions → coverage → regression → signoff 骨架参考业界做法，但目录齐全或
`UVM_ERROR=0` 不等于标准认证、完整 CPU ISA 验证或芯片签核；每个组件规模被缩小到“能亲手看懂”，
需按实现/编译/执行/覆盖/签核证据分别判断。

---

## 8. 四周学习路线建议

| 周 | 目标 | 具体动作 |
|---|---|---|
| 第 1 周 | 跑通 + 看懂架构 | 跑通 `compile.sh`/`run_test.sh`/`regress.py`；读 3 份 plan 文档；读 `tb_top.sv` 和 `soc_if.sv`；用 Verdi 看一次 smoke 波形 |
| 第 2 周 | 掌握 UVM 组件 | 精读 `axi_monitor`、`apb_monitor`、`irq_monitor`、`reset_driver`、`soc_env`、`soc_base_test`；做练习 1、2、3 |
| 第 3 周 | 激励与检查 | 精读 virtual sequence、scoreboard、RAL、DPI-C；做练习 4、5、6；尝试自己写一个新固件场景 |
| 第 4 周 | 流程与签核 | 跑多 seed 回归；开 `COV=1` 看 code coverage；读 `06_Tools_and_Scripts/` 与 `08_Analysis_and_Signoff/`；写一份自己的 test report；做练习 7/8 |

---

## 9. 常用命令与排错速查

| 目的 | 命令 / 位置 |
|---|---|
| 编译 UVM 环境 | `./06_Tools_and_Scripts/compile/compile.sh`（`clean` 清理；`COV=1` 开代码覆盖率） |
| 跑单测 | `./06_Tools_and_Scripts/simulation/run_test.sh <test> <seed> [dump]` |
| 看某测试 log | `05_Verification/work/logs/<test>_seed<seed>.log` |
| 回归 | `python3 06_Tools_and_Scripts/regression/regress.py --suite soc --seeds 1` |
| 覆盖率 | `./06_Tools_and_Scripts/coverage/gen_coverage_report.sh` → `05_Verification/05_Coverage/coverage_report/dashboard.html` |
| 波形 | dump=1 后 `verdi -dbdir 05_Verification/work/simv_uvm.daidir -ssf 05_Verification/work/wave.fsdb &` |
| 典型错误 `UVM_ERROR ... [SB_CHK]` | 看 `soc_env_cfg` 的 expectation 开关是否与该测试场景匹配 |
| 典型错误 `VSEQ timeout` | 固件没跑到 `__exit`/`__fail`：检查固件编译、地址映射（linker.lcf）、`inst.pat/data.pat` 是否最新 |
| 典型错误 AXI_SVA 失败 | 检查 `tb_top.sv` 探针是否接对（尤其 arready 经过 axi_fifo 后是 `fifo_biu_arready`） |

---

## 10. 术语速查（中英对照）

- **DUT** Design Under Test，被测设计
- **UVM** Universal Verification Methodology，SystemVerilog 验证方法学（IEEE 1800.2）
- **VIP** Verification IP，协议验证 IP（AXI/APB/UART 等的 driver/monitor/checker）
- **Agent** UVM 中封装某接口所有验证组件的容器
- **Sequence / Virtual Sequence** 事务级/跨接口激励序列
- **Scoreboard** 记分板，比对实际与期望
- **Reference Model / Golden Model / ISS** 参考模型 / 黄金模型 / 指令集模拟器
- **RAL** Register Abstraction Layer，寄存器抽象层
- **SVA** SystemVerilog Assertions，断言
- **Coverage Closure** 覆盖率收敛（把未覆盖项补测试或给出 waiver）
- **Regression** 回归测试（多测试 × 多 seed）
- **Linear/FVP/CDC/RDC/UPF** 代码检查/形式验证/时钟域交叉/复位域交叉/统一功耗格式

---

*本文档随环境演进更新：如新增 active agent、DMA/多 timer 测试、UPF 等，请同步更新
`05_Verification/00_Verification_Plan/` 与 `05_Coverage/coverage_plan.md`。*
