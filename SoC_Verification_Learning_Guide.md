# SoC 验证环境学习指南（以本项目的 minimal C910 SoC 为标本）

> 写给第一次接触 SoC 验证环境的读者。先从“程序如何启动、SoC 如何运转、什么是烧 bin”
> 讲起，再讲“业界标准的 SoC 验证环境长什么样”，对照本项目的文件和代码，最后给出
> 运行命令、扩展练习和学习路线。建议按目录顺序阅读，第 0 节是后文所有内容的基础。

## 目录

- [0. 先导篇：SoC 是怎么一步一步跑起来的](#0-先导篇soc-是怎么一步一步跑起来的)
  - [0.1 一句话先记住主线](#01-一句话先记住主线)
  - [0.2 先把“烧 bin”讲清楚](#02-先把烧-bin讲清楚)
  - [0.3 这个最小 SoC 的地址地图和总线路径](#03-这个最小-soc-的地址地图和总线路径)
  - [0.4 从上电/复位到进入 main：一步一步看启动](#04-从上电复位到进入-main一步一步看启动)
  - [0.5 main 之后 SoC 如何运转](#05-main-之后-soc-如何运转)
  - [0.6 程序怎样结束，testbench 怎样判定 PASS/FAIL](#06-程序怎样结束testbench-怎样判定-passfail)
  - [0.7 最小仿真、UVM 回归和固件是什么关系](#07-最小仿真uvm-回归和固件是什么关系)
  - [0.8 如果搬到真实芯片上，还需要补什么](#08-如果搬到真实芯片上还需要补什么)
  - [0.9 completion mailbox 深入拆解：硬件、固件、UVM 三端如何配合](#09-completion-mailbox-深入拆解硬件固件uvm-三端如何配合)
  - [0.10 本节自检问题与源码索引](#010-本节自检问题与源码索引)
- [1. 先建立全局观：验证环境到底是什么？](#1-先建立全局观验证环境到底是什么)
- [2. 业界标准的 SoC 验证环境长什么样？](#2-业界标准的-soc-验证环境长什么样)
  - [2.1 UVM 的分层架构（模块级通用结构）](#21-uvm-的分层架构模块级通用结构)
  - [2.2 SoC 级验证和模块级有什么不同？](#22-soc-级验证和模块级有什么不同)
  - [2.3 标准的验证流程（业界 Project Flow）](#23-标准的验证流程业界-project-flow)
- [3. 本项目的验证环境全景](#3-本项目的验证环境全景)
  - [3.1 架构图](#31-架构图)
  - [3.2 一次 `soc_smoke_test` 的完整生命周期](#32-一次-soc_smoke_test-的完整生命周期)
  - [3.3 各组件在本项目中的实现（文件对照）](#33-各组件在本项目中的实现文件对照)
  - [3.4 RAL prediction、reference model、scoreboard、ISS 的区别](#34-ral-predictionreference-modelscoreboardiss-的区别)
  - [3.5 本项目的“C + UVM”双激励思想](#35-本项目的c--uvm双激励思想)
- [4. 怎么跑起来](#4-怎么跑起来)
- [5. 建议的代码阅读顺序（由浅入深）](#5-建议的代码阅读顺序由浅入深)
- [6. 动手练习（推荐按顺序做）](#6-动手练习推荐按顺序做)
  - [练习 1：加一个测试 / 改 expectation](#练习-1加一个测试--改-expectation)
  - [练习 2：加一个 SVA](#练习-2加一个-sva)
  - [练习 3：加一个 coverpoint](#练习-3加一个-coverpoint)
  - [练习 4：写一个负向用例（已实现，可扩展）](#练习-4写一个负向用例已实现可扩展)
  - [练习 5：C 固件 + UVM 联动](#练习-5c-固件--uvm-联动)
  - [练习 6：RAL 进阶（task/function 与独立检查）](#练习-6ral-进阶taskfunction-与独立检查)
  - [练习 7：独立 active IP bench（已实现）](#练习-7独立-active-ip-bench已实现)
  - [练习 8：看波形定位问题](#练习-8看波形定位问题)
- [7. 本项目简化了什么 & 真实工业环境是什么样](#7-本项目简化了什么--真实工业环境是什么样)
- [8. 四周学习路线建议](#8-四周学习路线建议)
- [9. 常用命令与排错速查](#9-常用命令与排错速查)
- [10. 术语速查（中英对照）](#10-术语速查中英对照)

---

## 0. 先导篇：SoC 是怎么一步一步跑起来的

这一节回答初学者最常问的三个问题：

1. 芯片或仿真“上电”以后，CPU 到底从哪里开始执行？
2. “烧 bin”是在烧什么？为什么要有 `inst.pat`、`data.pat` 两个文件？
3. 程序怎么知道这次跑哪个测试？跑完以后 testbench 怎么知道它是 PASS 还是 FAIL？

### 0.1 一句话先记住主线

```text
测试平台预装程序、配置本次测试场景
        ↓
释放复位
        ↓
C910 从地址 0x0 取第一条指令（ROM 里的 crt0 __start）
        ↓
crt0 初始化寄存器、栈、异常向量和 Cache
        ↓
跳转 main()
        ↓
从 completion mailbox 读取 scenario / seed
        ↓
执行场景：访问 SRAM、配置 Timer、处理中断或错误响应
        ↓
把 PASS / FAIL 写入 completion mailbox
        ↓
testbench / UVM monitor 看到完成记录，做 drain，结束仿真
```

可以把整个过程想成“一台刚上电的电脑”：CPU 先执行最早的一小段启动代码（本项目就是
`crt0`），把运行环境准备好，再进入 C 语言的 `main()`；`main()` 做完测试，通过一个约定
好的“完成信箱”告诉外面的测试平台“我跑完了，结果是 PASS 还是 FAIL”。

### 0.2 先把“烧 bin”讲清楚

#### 真实芯片里的“烧录”

CPU 不理解 C 语言，也不理解 ELF 文件。它只会根据 PC（程序计数器）去存储器取机器码。

真实 SoC 的启动一般是这样：

```text
上电 → 时钟稳定 → 复位释放
     → CPU 从固定复位地址取指
     → 执行芯片内部 BootROM
     → BootROM 初始化时钟/DDR 等基础硬件
     → 从 Flash / SD / eMMC / UART 等读取下一级程序
     → 把程序搬到 SRAM / DDR
     → 跳转到用户程序
```

所谓“烧 bin”，本质上就是：

> 把编译链接好的机器码和初始化数据，写到芯片启动后会用到的存储介质和地址上。

常见的“烧录”方式包括：

| 方式 | 说明 |
|---|---|
| 烧到 NOR Flash | Flash 挂在固定地址，CPU 复位后可以直接从 Flash 取指 |
| 烧到 eMMC / SD 卡 | 由 BootROM 或 Bootloader 先读出来，再搬到 DDR |
| JTAG 下载 | 调试器直接写 SRAM / DDR，然后让 CPU 跳到对应地址 |
| 写内部 ROM | 通常是芯片制造阶段的 mask ROM 或一次性可编程存储器，普通用户不能反复改写 |

关键点：**无论文件叫 `.bin`、`.hex` 还是 `.pat`，CPU 只关心“某个地址上的字节是不是正确
的机器码”**。ELF 是带段表、符号和调试信息的容器，真正运行时必须先被加载成内存镜像。

#### 我们这个最小 SoC 里的“烧 bin”

本项目没有真的 Flash 控制器，也没有 BootROM 下载流程。它用 RTL/行为模型来模拟存储器和
外设：

- ROM 模型：`04_RTL/memory/axi_rom128.v`
- SRAM 模型：`04_RTL/memory/axi_slave128.v`
- Timer：`04_RTL/peripheral/timer.v`
- Completion mailbox：`04_RTL/peripheral/soc_mailbox.v`

固件构建入口在 `sw/Makefile`，它把汇编启动代码、C 代码和链接脚本变成仿真用的内存镜像：

```text
sw/src/crt0.s + sw/test_min.c
        ↓ riscv64-unknown-elf-gcc 编译
crt0.o + test_min.o
        ↓ 按 sw/src/linker.lcf 链接
sw/build/test_min.elf
        ↓ objcopy 按 section 提取成 SREC
sw/build/test_min_inst.hex（.text/.rodata 等）
sw/build/test_min_data.hex（.data/.bss 等）
        ↓ tools/Srec2vmem 转换
sw/build/inst.pat   → 仿真时装进 ROM
sw/build/data.pat   → 仿真时装进 SRAM
```

为什么要拆成两个文件？因为链接脚本 `sw/src/linker.lcf` 给不同 section 分配了不同地址：

| 脚本定义 | 地址 | 内容 | 运行时放在哪 |
|---|---|---|---|
| `MEM1` | `0x0000_0000` 起 256KB | `.text`、`.rodata` | ROM |
| `MEM2` | `0x0004_0000` 起 | `.data`、`.bss` | SRAM |
| `__kernel_stack` | `0xee000` | 栈顶 | SRAM |

在 `sim/tb_min.v:61` 和 `05_Verification/01_UVM_Environment/tb/tb_top.sv:574` 的 testbench
初始化代码里，仿真开始时（复位释放之前）会：

1. 把 ROM/SRAM 仿真模型数组清零；
2. 用 `$readmemh` 读入 `inst.pat` 和 `data.pat`；
3. 通过层次化路径**直接写** ROM/SRAM 模型的内部 `mem[...]` 数组：

   ```text
   dut.x_axi_rom128.x_f_spsram_rom.ramX.mem[i]
   dut.x_axi_sram128.x_f_spsram_large.ramX.mem[i + 0x4000]
   ```

4. `data.pat` 被放到 SRAM 的第 `0x4000` 个 128-bit 行，即字节地址 `0x40000`，正好对应
   `MEM2` 的起始地址。

这种直接改内存模型初值的方式通常叫 **backdoor 加载**。它：

- 不是通过 AXI 总线写进去的；
- 不是通过 JTAG/UART 下载的；
- 等价于“真实板子上电前，程序已经预装进 Flash/ROM，数据已经放好在 SRAM”。

因此，在这个项目里，“烧 bin”更准确的说法是：**testbench 在复位释放前，把固件镜像
预装进 ROM/SRAM 仿真模型**。仿真结束后内存模型消失，下次仿真重新加载，并不是真的烧写
了非易失性存储器。

#### 常见误区

1. **ELF 不能直接当机器码运行**：CPU 执行时看到的是内存中的指令字节，ELF 只是封装。
2. **程序装错地址一定跑飞**：链接时按 `0x0` 和 `0x40000` 分配，加载时也必须放到对应
   地址；否则 CPU 复位后取到的是错误指令，表现为非法指令、异常或 timeout。
3. **`data.pat` 里没有搬运代码**：本项目的 `crt0.s` 没有实现“从 Flash 把 `.data` 复制到
   SRAM、把 `.bss` 清零”，因为 testbench 已经清零内存并预装了数据。搬到真实硬件时必须
   由 BootROM/Bootloader 或启动代码补齐这部分，详见 0.8 节。

### 0.3 这个最小 SoC 的地址地图和总线路径

`04_RTL/soc_top/soc_top.v` 将 CPU、互联和所有外设连接起来。地址空间大致如下：

| 地址范围 | 硬件模块 | 作用 |
|---|---|---|
| `0x0000_0000 ~ 0x0003_ffff` | AXI ROM（slave s0） | 存放指令和只读数据，CPU 复位后从这里取指 |
| `0x0004_0000 ~ 0x0fff_ffff` | AXI SRAM（slave s1） | 数据、栈、运行期变量和测试数据 |
| `0x1000_0000 ~ 0x1fff_ffff` | AXI→AHB→APB 桥 | 访问 APB 外设 |
| `0x1001_1000` | Timer（APB PS2） | 4 通道定时器 |
| `0x1001_6000` | completion mailbox（APB PS3） | 场景配置、seed、PASS/FAIL 完成字 |
| `0x2000_0000 ~ 0xff_ffff_ffff` | AXI error slave | 返回 SLVERR，用于负向测试 |
| `0xb000_0000` | C910 内部 PLIC/CLINT 等 | CPU 子系统内部 APB 空间 |

总线层次：

```text
C910 CPU BIU AXI Master（128-bit 数据）
        │
        ▼
AXI Interconnect（1 master → 4 slaves）
        ├── s0 ──> AXI ROM       @ 0x0000_0000
        ├── s1 ──> AXI SRAM      @ 0x0004_0000
        ├── s2 ──> AXI2AHB ──> AHB ──> AHB2APB ──> APB
        │                                       ├── PS2 Timer   @ 0x1001_1000
        │                                       └── PS3 Mailbox @ 0x1001_6000
        └── s3 ──> AXI Error Slave @ 0x2000_0000
```

中断路径：

```text
Timer timer_int[3:0]
        ↓
irq_concentrator
        ↓
xx_intc_vld[5:2]
        ↓
C910 内部 PLIC source 18~21
        ↓
CPU meip → 进入 trap handler
```

对应关系：Timer 通道 0~3 分别映射到 PLIC source 18~21。其中通道 0 接
`xx_intc_vld[2]`，再到 PLIC source 18。

### 0.4 从上电/复位到进入 main：一步一步看启动

下面以 `sim/tb_min.v` 的最小仿真为例（UVM 环境的启动链路相同，只是复位由 reset agent
驱动、仿真流程由 UVM test/virtual sequence 编排）。

#### 第 1 步：仿真时间 0，准备时钟、复位和存储器内容

1. `sim/tb_min.v:18` 产生 100MHz 时钟：

   ```verilog
   forever #5 clk = ~clk;
   ```

2. `sim/tb_min.v:23` 拉低复位：

   ```verilog
   rst_b = 1'b0;
   #200;
   rst_b = 1'b1;
   ```

   也就是前 200ns CPU 保持在复位状态，不会取指。

3. 在复位释放前，testbench 完成固件后门加载（`inst.pat` → ROM，`data.pat` → SRAM），
   并配置本次测试的 mailbox：

   ```text
   mailbox CFG  = {test_id[7:0], epoch[7:0], scenario[7:0], 8'hA5}
   mailbox SEED = sw_seed
   ```

   这两个值由 plusarg 决定：

   ```text
   +SW_TEST_ID=...
   +SW_SCENARIO=...
   +SW_SEED=...
   ```

   这就是“一份固件跑多种测试”的关键：固件在启动后通过读 mailbox 得知这次要执行哪个
   scenario、用哪个 seed、报告哪个 test_id。

4. 时钟和复位进入 `clk_rst_gen`，它把外部复位转换成内部 CPU 复位 `pad_cpu_rst_b`，
   采用“异步复位、同步释放”，避免复位释放正好踩在时钟边沿上。

#### 第 2 步：复位释放，CPU 从 0x0 取第一条指令

C910 的复位向量基址由 CPU wrapper 的 `pad_core0_rvba` 传入。在
`04_RTL/cpu/cpu_sub_system_axi.v:228` 中：

```verilog
.pad_core0_rvba (40'b0)
```

所以复位向量基址是 `0x0`。复位释放后 CPU 的第一条取指地址就是 `0x0000_0000`，它正好是：

- 链接脚本 `MEM1` 的起始地址；
- ROM 窗口的起始地址；
- `crt0.s` 中 `__start` 的位置。

取指路径：

```text
CPU PC = 0x0
  → AXI AR 读请求
  → interconnect 选择 slave s0
  → axi_rom128 返回指令数据
  → CPU 译码并执行
```

如果 ICache 已经使能，后续同一 cache line 的取指可能命中 ICache，不一定每次都出现在
AXI 总线上。

#### 第 3 步：执行 `crt0.s` 的 `__start`

`sw/src/crt0.s:26` 的 `__start` 就是这个最小系统的启动代码。它主要完成：

1. 打开 C910 扩展、浮点、向量、非对齐访问相关的 CSR；
2. 把所有通用寄存器清零；
3. 设置栈指针 `sp = __kernel_stack = 0xee000`；
4. 设置 trap 入口：

   ```asm
   la x3, __trap_handler
   csrw mtvec, x3
   ```

   后面 Timer 中断、load bus error 异常都会从这里进入；
5. 先 invalidate 再使能 ICache、DCache、BTB、BHT、IBP 等（通过 `mhcor`、`mhcr`、
   `mhint`、`mccr2` 等 C910 特定控制寄存器）；
6. `jal main` 跳转到 C 语言的 `main()`。

注意：本项目没有独立的 BootROM，ROM 里的 `crt0.s` 同时承担了“最早期启动代码”和
“C 运行环境初始化”的角色。C910 的启动代码使用了一些自定义 CSR，因此它不是一份通用的
RISC-V `crt0`，而是针对 C910 裁剪的。

### 0.5 main 之后 SoC 如何运转

#### 第 4 步：从 mailbox 读取测试场景

`main()` 一开始先读 mailbox：

```c
cfg = MAILBOX_CFG;                   /* 0x1001_6004 */
if ((cfg & 0xff) != 0xA5) fail();    /* 配置标志不合法直接 FAIL */
scenario = (cfg >> 8) & 0xff;
seed = MAILBOX_SEED;                 /* 0x1001_6008 */
```

读 mailbox 不是简单的内存读，而是一条完整的总线事务：

```text
C910 load 访问 0x1001_6004
  → AXI AR
  → interconnect s2
  → axi2ahb
  → AHB
  → ahb2apb
  → apb_bridge 选中 PS3
  → soc_mailbox 返回 cfg_word
```

当前固件支持以下场景（定义见 `sw/test_min.c` 开头的注释和 `main()` 的 `switch`）：

| scenario | 功能 |
|---|---|
| 0 | 完整 bring-up：SRAM 读写 + Timer 轮询 + Timer 中断 |
| 1 | 只测 SRAM 读写 |
| 2 | 只测 Timer 轮询 |
| 3 | 只测 Timer 中断/PLIC 路径 |
| 4 | 访问 AXI error 区域，预期产生 SLVERR/load bus error 并恢复 |
| 5 | 故意走 FAIL 路径，验证 completion 失败检测 |
| 6 | 四通道 Timer + PLIC source 18~21 的屏蔽、pending、优先级测试 |
| 7 | 基于 seed 的随机 SRAM 访问 + 四通道 Timer 配置测试 |

#### 第 5 步：SRAM 读写——理解 Cache 和总线

以 `test_memory()` 为例：

1. 先关闭 D-Cache：

   ```c
   csrci mhcr, 0x2
   fence iorw,iorw
   ```

   为什么必须关？如果 CPU 写 SRAM 时 D-Cache 命中，这次写可能只停留在 cache 里，并不会
   立刻产生 AXI 写事务。这样即使 SRAM 模型/AXI 写通路坏了，CPU 从 cache 读回仍可能“看起来
   正确”，无法真正验证 SRAM 写通路。

2. CPU 往 SRAM 地址 `0x0008_0000` 写数据：

   ```text
   CPU store
     → AXI AW/W 写事务
     → interconnect s1
     → axi_slave128
     → SRAM 模型按地址、WSTRB、lane 写入有效字节
   ```

3. CPU 再读回同一地址：

   ```text
   CPU load
     → AXI AR 读事务
     → interconnect s1
     → axi_slave128
     → AXI R 返回数据
   ```

4. 固件比较写入值和读回值，不一致就调用 `fail()`。

在 UVM 环境里，这个过程还会被被动 monitor 观察到：`axi_monitor` 把信号重建成事务，独立的
memory model / scoreboard 检查数据、地址、WSTRB 和响应，coverage collector 采样覆盖点。
所以固件自检是一层，UVM 的独立 checker 是另一层。

#### 第 6 步：Timer 访问——理解 AXI→AHB→APB

Timer 基址是 `0x1001_1000`，固件写寄存器例如：

```c
TIMER1_LOAD = 200;
TIMER1_CTRL = 0x7;
```

访问路径：

```text
CPU AXI 写 0x1001_1000
  → interconnect s2
  → axi2ahb
  → AHB
  → ahb2apb
  → apb_bridge 选中 PS2
  → timer APB 接口
```

APB 是两拍协议：

1. SETUP：`PSEL=1, PENABLE=0`
2. ACCESS：`PSEL=1, PENABLE=1`

当前 Timer 接口没有 PREADY/PSLVERR，是固定时序的简单 APB 接口。Timer 内部有 4 个计数器，
每个通道有 LOAD、CURRENT、CTRL、CLEAR、STATUS/RAW_STATUS。计数器由 `per_clk` 驱动，每个
周期递减，到点后置 raw pending 并产生 `timer_int`。

#### 第 7 步：Timer 中断——理解 PLIC 和 trap

以 scenario 3 为例：

1. 固件配置 PLIC 的优先级、使能位和 threshold；
2. 打开 CPU 的 MIE/MEIE；
3. 配置 Timer LOAD 和 CTRL，使能中断；
4. Timer 到点，拉高 `timer_irq[0]`；
5. `irq_concentrator` 把它送到 `xx_intc_vld[2]`；
6. C910 内部 PLIC 将其识别为 source 18；
7. CPU 通过 `mtvec` 进入 `__trap_handler`；
8. `crt0.s` 的 trap handler 根据 mcause 查 `vector_table`，跳到固件注册的中断 handler；
9. handler 读 PLIC CLAIM、清 Timer 中断、关闭 Timer、写 CLAIM COMPLETE，并设置标志；
10. 主程序看到标志后确认中断发生。

这个流程把 Timer、irq_concentrator、PLIC 和 CPU 异常入口串在了一起。

#### 第 8 步：错误响应和其他场景

- scenario 4 访问 `0x2000_0000`，AXI error slave 返回 SLVERR（`2'b10`）。C910 把它转成
  load bus error 异常（`mcause=5`），固件的 `load_fault_handler` 记录 `bus_err_seen=1`，
  修正 `mepc` 后 `mret` 回到安全位置。
- scenario 5 故意进入 `__fail`，验证 testbench 能否检测 FAIL 完成记录。
- scenario 6 验证 PLIC source 18~21 的优先级排序、threshold 屏蔽、enable 屏蔽和 pending
  保留。
- scenario 7 根据 seed 生成合法 SRAM 访问和四通道 Timer 操作，seed 记录在 `result.json`
  中，保证可复现。

### 0.6 程序怎样结束，testbench 怎样判定 PASS/FAIL

#### 第 9 步：`__exit` / `__fail` 写 completion mailbox

`main()` 正常返回后会回到 `crt0.s` 的 `__exit`（失败路径是 `__fail`）：

1. 执行 `sync`，确保前面的访存完成；
2. 写 `mcor=0x22`，写回/清理脏 D-Cache，保证 SRAM 写数据真正出现在 AXI 通路上；
3. 再执行 `sync`；
4. 读取 mailbox CFG 中的 `test_id` 和 `epoch`；
5. 拼出 32-bit completion 字：

   ```text
   [31:28] magic   = 0xC
   [27:20] test_id
   [19:12] epoch
   [11:4]  status  = 0x5A（PASS）或 0xA5（FAIL）
   [3:0]   version = 0x1
   ```

   例如 `test_id=1, epoch=1, PASS` 时是 `0xC01015A1`。

6. 通过 APB 写 mailbox 的 `+0x00` 偏移；
7. 进入 `__exit_park` 死循环，不再产生新的业务访问。

为什么要 park？因为函数返回后 CPU 不应继续跑飞，也不应继续发起新事务；让 CPU 停在安全
循环里，testbench 才能完成监控、drain 和结束流程。

#### 第 10 步：testbench / UVM 收尾

**最小 testbench（`sim/tb_min.v`）**直接观察 APB PS3 的 mailbox 写：

- magic 是否为 `0xC`
- version 是否为 `1`
- status 是 `0x5A` 还是 `0xA5`
- 有没有超过最大周期数

然后写 `run_case.report`（`TEST PASS` / `TEST FAIL`）并 `$finish`。

**UVM 环境**由 `soc_status_monitor` 做更严格的检查：

- 写地址是否为目标 mailbox；
- WSTRB 是否是完整 4 字节；
- magic / version / status 是否合法；
- `test_id` 是否匹配当前测试；
- `epoch` 是否匹配当前复位轮次；
- 是否重复完成、是否出现冲突完成；
- 检查阶段是否真的收到了期望的完成记录。

随后：

```text
soc_status_monitor 设置 state.fw_done / fw_pass
        ↓
virtual sequence 的 wait_fw_done() 返回
        ↓
soc_base_test::drain_before_drop() 等待 pending AXI/APB 归零并保持静默窗口
        ↓
drop objection → check_phase / report_phase
        ↓
run_test.sh / parse_logs.py 检查退出码、日志、UVM_ERROR/FATAL、completion 等
        ↓
生成 result.json
```

普通 SRAM 数据即使碰巧等于旧 magic 值也不会结束仿真，因为完成判定已经改成专用 mailbox
协议。

### 0.7 最小仿真、UVM 回归和固件是什么关系

- **同一份固件**：`sw/build/inst.pat`、`data.pat` 被 `sim/tb_min.v` 和 UVM 的 `tb_top.sv`
  共同加载。
- **最小仿真** `make run`：只有 `sim/tb_min.v` + `soc_top`，适合看清从复位到 mailbox
  PASS 的最原始链路；没有 UVM agent/scoreboard。
- **UVM 回归** `make regress`：在同一个 `soc_top` 外面包了 UVM 环境：
  - testbench 后门加载固件并配置 mailbox；
  - test/virtual sequence 控制复位和等待完成；
  - 被动 monitor 观察 AXI/APB/IRQ/reset；
  - scoreboard、reference model、RAL、coverage 做检查和统计；
  - runner 管理 build、seed、日志、结果和覆盖率。
- **IP bench**：不启动 C910，而是由 UVM active AXI/APB driver 单独驱动 Timer、SRAM、ROM
  或 bridge，复用同一套 monitor、checker 和 coverage 思路。SoC 测试中 CPU 固件是唯一的
  AXI master。

常用命令对应关系：

```text
make run
  → make fw（编译固件，生成 inst.pat/data.pat）
  → make rtl（VCS 编译 sim/tb_min.v + RTL）
  → 运行 simv_min，加载固件，等待 run_case.report

make regress SUITE=soc_smoke SEEDS=1
  → 读 05_Verification/06_Testplan/test_manifest.json
  → 确保固件和 UVM build 新鲜
  → run_test.sh 带 +UVM_TESTNAME / +SW_TEST_ID / +SW_SCENARIO / +SW_SEED 启动 simv_uvm
  → 固件从 mailbox 读取本次 scenario/seed 并执行
  → status_monitor/UVM 检查完成并收尾
```

更详细的 UVM 组件交互和一次 `soc_smoke_test` 生命周期见本文第 3 节。

### 0.8 如果搬到真实芯片上，还需要补什么

本项目的仿真环境为了聚焦验证方法，做了几处简化。理解这些差异有助于把仿真经验迁移到
真实 SoC：

1. **需要真正的非易失性启动介质**：仿真中的 ROM/SRAM 行为模型掉电即消失，每次仿真都从
   `.pat` 重新加载；真实芯片需要 Flash/eMMC/SPI Flash/ROM 保存固件。
2. **需要 BootROM 或 Bootloader**：真实系统通常由 BootROM 初始化时钟、PLL、DDR，再从启动
   介质读取用户镜像并搬运到 SRAM/DDR。本项目没有独立 BootROM，`crt0` 直接从 `0x0` 启动。
3. **启动代码要搬运 `.data`、清零 `.bss`**：本项目 testbench 在复位前清零内存并预装
   `data.pat`，所以 `crt0.s` 没有做这件事。真实板子上如果用户程序从 Flash 执行，通常需要在
   启动代码里把 `.data` 从加载地址复制到运行地址，并把 `.bss` 清零。
4. **烧录工具和启动地址要匹配**：真实平台可能需要 Flash 编程器、JTAG 下载器或量产工具；
   链接脚本中的 ROM/Flash/DDR 地址、复位向量和 BootROM 跳转地址都要同步调整。
5. **时钟/复位/电源更复杂**：本项目只有一个 100MHz 时钟源，`clk_rst_gen` 产生 CPU 复位；
   真实 SoC 还涉及 PLL、多时钟域、复位同步、电源域、低功耗上下电等（本项目 DMA/power
   属于 `NOT_IMPLEMENTED`/范围外，详见测试计划和 waiver 文档）。

### 0.9 completion mailbox 深入拆解：硬件、固件、UVM 三端如何配合

前面 0.6 从流程角度看了“程序怎样结束”。这一节把 completion mailbox 拆开讲清楚：
它不是一个普通内存，而是 **testbench、固件、mailbox RTL、UVM status monitor** 四方共同
遵守的“完成握手协议”。

#### 0.9.1 为什么不用以前的 WB magic 判定

早期做法是让固件往某一个寄存器写一个固定 magic 值，testbench 观察 CPU 的写回数据，
看到 magic 就结束测试。这种做法的风险是：

- 固件完全可能因为正常数据恰好等于 magic 而提前结束；
- 任何普通 SRAM 数据都可能“误触发”；
- 无法判断是哪个测试、哪一次复位、PASS 还是 FAIL；
- 无法发现重复完成、旧 epoch 的残留完成记录。

因此 EV-06 把它改成专用 mailbox 协议：**固定地址 + 结构化 32-bit 完成字 + test_id +
epoch + PASS/FAIL 状态 + 版本号 + WSTRB 检查 + 重复/冲突检查**。旧 WB magic
（`SOC_PASS_MAGIC` / `SOC_FAIL_MAGIC`）只保留在常量和自测里，用来证明“普通 SRAM 写到
这些值不会再结束仿真”。

#### 0.9.2 地址、寄存器和读写语义

completion mailbox 位于 APB PS3，基址 `0x1001_6000`：

| 偏移 | 名称 | 固件/CPU 侧权限 | 说明 |
|---|---|---|---|
| `+0x00` | COMPLETION | 写（读返回上次写入值） | 写入 32-bit completion word，触发完成判定 |
| `+0x04` | CFG | 只读 | `{test_id[7:0], epoch[7:0], scenario[7:0], 8'hA5}`，由 testbench 后门配置 |
| `+0x08` | SEED | 只读 | 本次随机场景 seed，由 testbench 后门配置 |

对应实现见 `04_RTL/peripheral/soc_mailbox.v`：

- 写：当 `psel && penable && pwrite` 且 `paddr[7:2] == 0` 时，把 `pwdata` 存入
  `completion_reg`；
- 读：在 APB SETUP 阶段（`psel && !pwrite && !penable`）采样 `prdata`，与 Timer 的
  寄存器读时序保持一致；
- 复位：`completion_reg` 在 `!presetn` 时清零；`cfg_word` 和 `cfg_seed` 没有固件写入口，
  它们在仿真开始时由 `tb_top` 通过层次化后门直接赋值。

CPU 写 completion 的完整路径是：

```text
C910 store 0x1001_6000
  → AXI AW/W（interconnect s2）
  → axi2ahb
  → AHB
  → ahb2apb
  → apb_bridge 选中 PS3
  → soc_mailbox 捕获 completion_reg
```

#### 0.9.3 一次完成握手的完整步骤

**第 1 步：testbench 下发本次测试身份和场景。**

回归脚本 `regress.py` 从 `test_manifest.json` 取参数，通过环境变量传给 `run_test.sh`，
再变成仿真 plusarg：

```text
+SW_TEST_ID=<test_id>
+SW_SCENARIO=<scenario>
+SW_SEED=<seed>
```

`05_Verification/01_UVM_Environment/tb/tb_top.sv:51` 在时间 0 读取 plusarg 并初始化
`tb_epoch = 1`，然后后门写 mailbox：

```text
cfg_word = {test_id[7:0], tb_epoch[7:0], scenario[7:0], 8'hA5}
cfg_seed = seed
```

同时 `soc_base_test::build_phase` 从 `SW_TEST_ID` 设置 `cfg.expected_test_id`，供后面的
status monitor 核对。

**第 2 步：复位释放，固件读取 CFG/SEED。**

initial reset 被复位监视器赋予 `state.epoch = 1`。CPU 启动后，`main()` 从
`0x1001_6004` 读取 CFG，检查低字节是否为 `0xA5`，取出 `scenario`，再从 `0x1001_6008`
取出 `seed`。注意：固件 main 阶段不会修改 CFG/SEED，它们一直保持只读；到了程序退出时
`__exit` / `__fail` 会重新读取 CFG，取出 `test_id` 和 `epoch` 来组装完成字。

**第 3 步：固件写 completion word。**

正常返回走 `__exit`，错误路径走 `__fail`（`sw/src/crt0.s:133` 和 `:163`）。两条路径
都做同样的关键动作：

1. `sync`；
2. 写 `mcor=0x22` 清理/写回脏 D-Cache，再 `sync`；
   这一步保证前面 SRAM 写入已经到达 AXI，不被 cache 留在 CPU 内部；
3. 从 mailbox `+0x04` 读回 CFG，提取 `test_id` 和 `epoch`；
4. 拼出 32-bit completion word：

   ```text
   [31:28] magic   = 4'hC
   [27:20] test_id = CFG[31:24]
   [19:12] epoch   = CFG[23:16]
   [11:4]  status  = 8'h5A（PASS）或 8'hA5（FAIL）
   [3:0]   version = 4'h1
   ```

   例如 `test_id=1, epoch=1, PASS` 时为 `0xC01015A1`；
   `test_id=1, epoch=1, FAIL` 时为 `0xC0101A51`。

5. 把该字通过 `sw x7, 0(x5)` 写到 mailbox `+0x00`；
6. 跳入 `__exit_park` / `__fail_park` 死循环，不再发起新的业务访问。

对应汇编逻辑：

```asm
lw   x6, 4(x5)        # 读 CFG
srli x7, x6, 24       # test_id
slli x7, x7, 20       # 放到 [27:20]
srli x8, x6, 16
andi x8, x8, 0xff     # epoch
slli x8, x8, 12       # 放到 [19:12]
or   x7, x7, x8
li   x9, 0xC00005A1   # magic=0xC, status=0x5A, version=1
or   x7, x7, x9
sw   x7, 0(x5)        # 写 completion
```

**第 4 步：UVM status monitor 接收并校验。**

在 UVM 环境里，`soc_status_monitor`（`agent/status_agent/status_monitor.svh`）订阅
`axi_agt.mon.ap`，即观察 CPU BIU 的 AXI 写事务。它的校验规则如下：

| 检查项 | 规则 | 失败报告 ID / 动作 |
|---|---|---|
| 方向/地址 | 必须是 AXI WRITE，地址精确等于 `0x1001_6000` | 其他地址忽略 |
| 数据拍 | `tr.data.size() != 0` | `STATUS_MON_FMT`，mark FAIL |
| WSTRB | 低 4 个 byte lane 必须全有效（`strb[0][3:0] == 4'hF`） | `STATUS_MON_FMT`，mark FAIL |
| magic/version/status | magic=`0xC`，version=`0x1`，status 只能为 `0x5A` 或 `0xA5` | `STATUS_MON_FMT`，mark FAIL |
| test_id | 必须等于 `cfg.expected_test_id[7:0]` | `STATUS_MON_TESTID`，mark FAIL |
| epoch | 必须等于当前 `state.epoch[7:0]` | `STATUS_MON_EPOCH`，mark FAIL |
| 重复完成 | 同一 epoch 已接受过相同 test_id/status | `STATUS_MON_DUP`，拒绝且不覆盖原状态 |
| 冲突完成 | 同一 epoch 已接受过 PASS，又收到 FAIL（或反过来） | `STATUS_MON_CONFLICT`，拒绝且不覆盖原状态 |
| 最终缺失 | `expect_fw_completion=1` 但 check_phase 时 `fw_done==0` | `STATUS_MON` 报错 |
| 完成记录 | 合法时记录 `fw_test_id/fw_epoch/fw_done/fw_pass/fw_fail/fw_status_code` 并触发 `fw_done_ev` | `STATUS_MON` 打印 accepted 日志 |

注意最后两种校验失败的区别：

- 格式、test_id、epoch 错误会调用 `mark_fw_done(0)`，让等待方**立即以 FAIL 结束等待**，
  而不是一直等到 timeout；
- 重复/冲突完成不会改写已经接受的完成状态，但会报 `UVM_ERROR`，测试最终不会 PASS。

**第 5 步：等待、drain 和最终判定。**

- `soc_shared_state` 保存 `fw_done / fw_pass / fw_fail / fw_test_id / fw_epoch /
  fw_status_code`，以及 `fw_done_ev` 事件；
- `soc_base_vseq::wait_fw_done()` 每个时钟检查 `state.fw_done`，默认最多等
  `cfg.max_fw_cycles`（200000 周期）；超时会调用 `mark_fw_done(0)` 并报 UVM_ERROR；
  收到 PASS 打印 cycles，收到 FAIL 报错误；
- `soc_scoreboard::check_phase` 在 `expect_fw_pass=1` 时要求 `state.fw_pass==1`；
  固件 FAIL 自己也是被测对象的 `soc_fw_fail_test` 会把 `expect_fw_pass` 设为 0；
- `soc_base_test::drain_before_drop()` 等待 pending AXI/APB 归零并保持静默窗口；
- coverage collector 只有在 `state.fw_done` 后才采样 `cg_fw`。

对于 `sim/tb_min.v`，逻辑更简单：它直接观察 APB PS3 的写信号，只检查 magic、version 和
status（PASS/FAIL）并写 `run_case.report`；完整 test_id/epoch/WSTRB/重复/冲突检查是在
UVM 环境的 `status_monitor` 里做的。

#### 0.9.4 reset 与 epoch：为什么旧 epoch 的完成会被拒绝

`epoch` 是测试平台维护的“复位轮次标签”，DUT 接口本身没有 epoch 信号。它的更新分两路：

1. `tb_top.sv:60` 在 `negedge crg_if.rst_n` 且 `$time > 0` 时执行：
   - `tb_epoch++`；
   - 用新的 `tb_epoch` 重新后门写 `cfg_word`，所以重新启动的固件读到的 epoch 是新值；
2. `reset_monitor` 观察到复位有效时：
   - `cfg.state.epoch++`；
   - 广播 `RESET_ASSERT` 事件；
   - `soc_scoreboard::write_sb_reset` 在 reset ASSERT 时清空 `state.clear_completion()`、
     复位 Timer reference model 和 RAL；
3. `status_monitor` 在下一次收到完成字时调用 `check_epoch_tracking()`：发现
   `state.epoch` 变了，就清空 `seen_this_epoch`，允许新 epoch 接受第一次完成；
4. 如果旧固件或异常路径在新 epoch 写下旧 epoch 的完成字，会被 `STATUS_MON_EPOCH` 拒绝；
5. 新固件重新从 ROM 启动、读新的 CFG 并写新 epoch 的完成字后，测试才真正完成。

所以 `soc_reset_test` 的 manifest 备注是 “mid-traffic reset with epoch-2 completion”：
第一次启动 epoch=1，中途流量中复位后第二次启动 epoch=2，最终验证的是 epoch=2 的 PASS
完成记录。

> **限制说明**：epoch 是 TB 在 mailbox CFG 中注入的标签，不是硬件接口自带的事务 epoch
> 位。因此它证明的是“mailbox 完成协议与 TB 复位轮次对齐”，不能单独解决 AXI 同 ID 重用
> 的可观测性问题；后者仍需要无请求响应检查、独立数据 oracle 和覆盖/复位隔离窗口等机制
> （见 EV-05 和图/文档中的 reset 说明）。

#### 0.9.5 自测如何证明这套协议真的能检错

仅靠正常测试得到 PASS 还不够，环境还专门有正负自测：

1. **`soc_completion_selftest`（`03_Testcase/env_selftest/soc_completion_selftest.svh`）**
   直接构造合成的 `axi_item` 喂给 `soc_status_monitor`，覆盖：
   - 普通 SRAM 写入旧 WB magic：必须被忽略；
   - 错 magic、错 version、错 status、WSTRB 不完整：必须报 `STATUS_MON_FMT` 并 mark FAIL；
   - 错 test_id：必须报 `STATUS_MON_TESTID`；
   - 错/过期 epoch：必须报 `STATUS_MON_EPOCH`；
   - 合法 PASS/FAIL：必须接受并记录正确 metadata；
   - 同 epoch 重复完成：必须报 `STATUS_MON_DUP`；
   - 同 epoch PASS/FAIL 冲突：必须报 `STATUS_MON_CONFLICT`；
   - epoch 轮转后旧完成字被拒、新 epoch 完成字被接受。
2. **`soc_fw_fail_test`** 真实运行 firmware scenario 5，固件跳到 `__fail` 写 FAIL 完成字；
   test 期望有界时间内收到 `fw_done=1, fw_pass=0, fw_status_code=0xA5`，并且
   `expect_fw_pass=0` 避免 scoreboard 把“预期 FAIL”当成失败。
3. **`soc_reset_test`** 真实运行中途复位流程，验证旧状态清空和 epoch=2 completion。

这套自测用 `protocol_selftest_catcher` 精确匹配期望的 report ID 和次数，并检查没有额外
意外错误；这和项目原则“环境故障注入自测成功，与 DUT 正常功能回归 PASS 分开统计”一致。

#### 0.9.6 观察点、局限和可以继续增强的地方

- **UVM 的观察点在 CPU AXI 侧**：`status_monitor` 通过 `axi_monitor` 观察 CPU 写
  mailbox 地址的 AXI 事务；`sim/tb_min.v` 则直接观察 APB PS3 的 `psel_s3` 写。
- **当前 bridge checker 覆盖 Timer 窗口**：`soc_bridge_checker` 只关联
  `0x1001_1000 ~ 0x1001_1fff`（Timer APB 窗口）的 AXI↔APB 转换；mailbox 位于 PS3
  `0x1001_6000`，目前没有独立的 APB PS3 monitor 去复查“AXI 侧看到完成字”和“mailbox
  RTL 真正收到完成字”之间是否一致。如果后续要把这条通路也做成独立端到端检查，可以在
  `tb_top` 探针中增加 `psel_s3`/mailbox APB 观察，并把它接入 scoreboard。这是当前实现
  的观察边界，应当在文档中明确，而不是假定已经检查。
- **CFG/SEED 后门注入是验证环境手段**：真实产品不会让 testbench 直接写内部寄存器；真实
  芯片中这类信息通常来自 BootROM、启动引脚、Flash 配置区、调试寄存器或测试控制模块。
  仿真里保留这个“测试控制邮箱”，是为了让同一份固件支持多场景、多 seed、多 epoch。
- **completion 只证明场景走到了退出点并满足协议**：它不能替代 memory model、Timer
  oracle、IRQ/PLIC 检查、bridge checker 和 SVA。只有这些独立检查同时通过，才算当前场景
  验证通过。

建议对照阅读：

| 主题 | 文件 / 位置 |
|---|---|
| mailbox RTL（COMPLETION/CFG/SEED） | `04_RTL/peripheral/soc_mailbox.v` |
| mailbox 地址常量、completion 字段/构造函数 | `05_Verification/01_UVM_Environment/common/soc_defs.svh` |
| 固件读取 CFG/SEED、场景选择 | `sw/test_min.c` |
| `__exit` / `__fail` 组装并写 completion、park | `sw/src/crt0.s`、`sw/src/linker.lcf` |
| testbench 后门配置 CFG/SEED、epoch 递增 | `05_Verification/01_UVM_Environment/tb/tb_top.sv` |
| UVM completion 校验与错误分类 | `05_Verification/01_UVM_Environment/agent/status_agent/status_monitor.svh` |
| 共享状态 flags/event | `05_Verification/01_UVM_Environment/common/soc_shared_state.svh` |
| 等待完成、超时判定 | `05_Verification/02_Sequence/soc_virtual_sequence/soc_base_vseq.svh` |
| drain、base test 收尾 | `05_Verification/01_UVM_Environment/env/soc_base_test.svh` |
| completion 正负自测 | `05_Verification/03_Testcase/env_selftest/soc_completion_selftest.svh`、`soc_fw_fail_test.svh` |
| reset/epoch 场景 | `05_Verification/03_Testcase/reset_test/soc_reset_test.svh`、`05_Verification/02_Sequence/soc_virtual_sequence/soc_reset_vseq.svh` |
| 最小 testbench 的 APB 完成监视 | `sim/tb_min.v` |

### 0.10 本节自检问题与源码索引

读完这一节，应该能回答：

1. CPU 复位释放后第一条指令的地址是多少？为什么是这个地址？
2. `inst.pat` 和 `data.pat` 分别被装到哪个地址？通过什么方式装入？
3. 为什么 SRAM 测试要关闭 D-Cache？完成前为什么要写 `mcor`？
4. Timer 的一次 APB 写要经过哪些总线桥？
5. Timer 中断怎样从 `timer_irq[0]` 到达 CPU 的 trap handler？
6. completion mailbox 的三个寄存器分别是什么？32-bit completion 格式是什么？
7. UVM status monitor 会检查哪些内容？哪类错误会立即 mark FAIL，哪类错误只报错并拒绝
   覆盖？
8. reset 前后 `epoch` 如何变化？为什么旧 epoch 的 completion 会被拒绝？
9. 为什么旧 WB magic 不再作为完成依据？如何证明普通 SRAM 写 magic 不会误触发？
10. 当前 UVM 对 completion 的观察点在哪里？它没有覆盖到的硬件通路是什么？
11. 真实芯片的 BootROM/Bootloader 需要额外做哪些本项目 testbench 替我们完成的事情？

建议对照阅读：

| 主题 | 文件 / 位置 |
|---|---|
| 固件构建与镜像拆分 | `sw/Makefile`、`sw/src/linker.lcf` |
| 启动代码、异常向量、completion/fail | `sw/src/crt0.s` |
| 测试场景与 mailbox 协议 | `sw/test_min.c`、`04_RTL/peripheral/soc_mailbox.v` |
| SoC 顶层和地址连接 | `04_RTL/soc_top/soc_top.v` |
| CPU 复位向量基址 | `04_RTL/cpu/cpu_sub_system_axi.v` |
| Timer 与中断汇聚 | `04_RTL/peripheral/timer.v`、`04_RTL/interrupt/irq_concentrator.v` |
| 最小 testbench、固件加载、完成监视 | `sim/tb_min.v` |
| UVM testbench、后门加载、完成检查 | `05_Verification/01_UVM_Environment/tb/tb_top.sv`、`05_Verification/01_UVM_Environment/agent/status_agent/status_monitor.svh` |
| 一次 UVM 测试的完整生命周期 | 本文第 3.2 节 |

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
