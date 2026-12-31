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
      │ 软件：C 固件/驱动     │       │ 固件自检 (PASS/FAIL 魔数)  │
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
   - `tb_top` 实例化 `soc_top`、5 个 interface、4 个 SVA 模块；
   - `tb_top` 的 initial 块把 `inst.pat` 加载进 ROM 模型、`data.pat` 加载进 SRAM 模型；
   - `uvm_config_db::set` 注册 5 个 virtual interface；`run_test()` 启动 UVM。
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
        3 timer IRQ；4 ERR 区 load 期望 SLVERR + 异常恢复；5 主动 FAIL；6 PLIC 18..21 全源测试）；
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

> **注意（当前实现局限）**：上面“采样 C910 WB 数据碰巧等于 magic 来结束仿真”是
> bring-up 阶段的简化完成协议，不是规范化 SoC 验证的完成协议。普通数据碰巧等于旧
> magic、重复/错误 test 的完成、cache/fence 可见性或停车路径都可能产生误判或漏判。
> 目标方案见 `Verification_Requirements.md` 中 REQ-COMP-001..004（专用
> mailbox/tohost 完成事件 + test_id/epoch/status，Issue #2 EV-06）。
>
> 同样，单 master 不能推出总线全局 in-order；AXI 检查必须按 ID 匹配并允许合法的跨 ID
> 反序返回（REQ-AXI-007）。

### 3.3 各组件在本项目中的实现（文件对照）

| UVM 概念 | 本项目文件 | 说明 |
|---|---|---|
| item | `agent/axi_agent/axi_item.svh`、`agent/apb_agent/apb_item.svh`、`agent/irq_agent/irq_item.svh`、`agent/reset_agent/reset_item.svh` | 分别表示 AXI/APB/IRQ 事件/复位请求 |
| monitor | `axi_monitor.svh`、`apb_monitor.svh`、`irq_monitor.svh` | 采样 `mon_cb` clocking block，组装成 item 发 analysis_port |
| driver | `agent/reset_agent/reset_driver.svh` | 唯一 active driver：驱动复位；总线 agent 为 passive（CPU 固件是总线 master） |
| agent | `*_agent.svh` | 打包 monitor/driver/sequencer |
| sequencer | `virtual_sequencer/soc_virtual_sequencer.svh`、`reset_agent` 内 `uvm_sequencer#(reset_item)` | 虚序列通过 vsqr 访问 reset sequencer 和 cfg/state |
| sequence | `02_Sequence/...` | 复位/等待固件/中断等待/模板序列 |
| scoreboard | `scoreboard/soc_scoreboard.svh` | AXI 区域/响应检查、APB 地址/回读、IRQ 计数、expectation 检查 |
| reference model | `reference_model/soc_ref_model.svh` + `dpi/soc_dpi_model.c` | timer load/ctrl 影子 + DPI-C 区域译码/PLIC ID 映射 |
| RAL | `env/ral/timer_reg_block.svh` + `apb_reg_adapter.svh` | 4 通道 timer 寄存器模型；passive predictor 更新 mirror |
| coverage | `05_Coverage/**` | AXI/APB/交叉/功能 covergroup + collector |
| assertions | `04_Assertion/**` | AXI/APB/reset/SoC SVA 模块（tb_top 实例化） |
| env | `env/soc_env.svh`、`env/soc_env_cfg.svh` | 组装所有组件；cfg 控制检查开关 |
| test | `03_Testcase/**`、`env/soc_base_test.svh` | 8 个测试类（5 个功能 + 3 个占位） |
| tb top | `tb/tb_top.sv` | DUT、接口、探针、固件加载、SVA 实例化、config_db、run_test |

### 3.4 本项目的“C + UVM”双激励思想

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

当前实测结果（Issue #2 第三批 EV-06..09 完成后，单 seed）：`soc` 10/10、`env_selftest` 7/7、
`ip_bench` 4/4 PASS，UVM_ERROR=0。DMA/power/stress 仍为占位用例，不能当作对应功能或随机压力
已充分验证的证据；覆盖模型已加入 memory/PLIC/bridge 等新场景，最新覆盖率需用 `COV=1` 重跑生成。
要求契约、已完成项与 PLIC 观测限制见 `05_Verification/00_Verification_Plan/Verification_Requirements.md`
与 `Verification_Environment_Spec.md`。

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

## 6. 动手练习（推荐按顺序做，每题都能在现有环境里快速验证）

### 练习 1：加一个测试 / 改 expectation
- 复制 `soc_smoke_test` 为 `soc_smoke2_test`，在 `configure_cfg()` 里加
  `cfg.expect_apb_activity=1; cfg.expect_timer_ops=1;`，在 `soc_uvm_pkg.sv` 里 include，
  用 `run_test.sh soc_smoke2_test` 跑通。

### 练习 2：加一个 SVA
- 在 `soc_assertions.sv` 增加：`timer_irq[3:1]` 在复位释放后前 1000 周期内不应出现（最小固件只用 timer1）。
- 观察 assertion 是否误报（思考：如果固件以后用到 timer2 呢？如何用 `disable iff` / 局部断言？）。

### 练习 3：加一个 coverpoint
- 在 `axi_cov.svh` 的 `cg_axi` 增加 `cp_addr_high`（地址高 4 位），或在 `apb_cov.svh`
  给 timer 寄存器加 cross。重新编译→回归→看覆盖率变化。

### 练习 4：写一个负向用例（很有价值）
- 修改固件（可以新建 `sw/test_err.c`）读/写 `0x2000_0000`（ERR 区域），
  期望 AXI 返回错误响应；在 UVM 里加 `ax_err` 期待或 scoreboard 开关。
  这会覆盖 `axi_cov` 里目前 0% 的 `err`/`resp.err` bins。

### 练习 5：C 固件 + UVM 联动
- 在固件里让 timer2 也产生中断（PLIC source 19），在 `irq_monitor` 观察 timer_irq[1]，
  在 `soc_interrupt_test` 里检查 `timer_irq_cnt[1] > 0`。

### 练习 6：RAL 进阶
- 目前 RAL 只有 passive predictor：APB monitor 被动观测到的访问更新 mirror，
  `report_phase` 里只能用零时间函数 `get_mirrored_value()` 打印镜像。
- 注意：`mirror()` / `write()` / `read()` 都是 **task**，只能放在 `run_phase` 或
  sequence 中调用，不能在 function 类型的 `report_phase` 中调用；并且只有存在有效
  前门访问路径（例如独立 IP bench 中的 active APB master）时才应做主动 RAL 测试。
- 正确的前门检查写法示意（在 sequence / run_phase 中）：
  ```systemverilog
  uvm_status_e status;
  env.regmodel.t1_load.mirror(status, UVM_CHECK, UVM_FRONTDOOR);
  ```
  当前 SoC 环境没有额外 active APB master 驱动 DUT 总线，因此只做：
  ```systemverilog
  // report_phase (function): zero-time only
  `uvm_info("RAL", $sformatf("t1_load mirror=0x%08h",
            env.regmodel.t1_load.get_mirrored_value()), UVM_LOW)
  ```
- 打印 mirror 不等于完成独立检查；mirror 只是 predictor 的观测/期望副本，
  Timer 计数、clear 副作用和中断行为仍需独立 reference model + scoreboard 检查。
  再进阶：如果以后有 active APB master，实现 `uvm_reg_frontdoor` 做真正前门读写。

### 练习 7：接入一个 active bus agent（进阶）
- 当前 AXI/APB 都是 passive（DUT 没有外部 master 端口）。思考并尝试：
  - 若给 `soc_top` 增加“验证专用 mux”（`ifdef VERIF_ACTIVE_APB`），如何实现 APB driver/sequencer？
  - 把它挂到 `soc_virtual_sequencer` 上，用 `apb_timer_cfg_seq` 真正通过 APB 驱动 timer。

### 练习 8：看波形定位问题
- 用 `run_test.sh soc_reset_test 1 1` 生成 `wave.fsdb`，在 Verdi 里观察
  `tb_top.dut.timer_irq`、`xx_intc_vld`、`plic_core0_me_int` 的时序关系，
  验证 SVA `p_timer0_to_plic` 的窗口为什么是 100 周期。

---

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
| 检查规模 | 8 个 test、~5000 cycles | 数百 test、百万~十亿 cycle、多子系统并行 |

**重要认知**：真实项目里这些是逐步搭起来的；你现在拥有的这套骨架（plan → env → sequences →
tests → assertions → coverage → regression → signoff）在结构上已经是业界标准，
只是每个组件规模被缩小到“能亲手看懂”。把这个骨架理解透，再迁移到公司/大项目，
只需要把每个方格换成更完善的实现。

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
