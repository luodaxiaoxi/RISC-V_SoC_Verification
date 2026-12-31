# SoC Architecture Specification

| 属性     | 内容                             |
| ------ | ------------------------------ |
| 文档名称   | SoC Architecture Specification |
| 文件名称   | `SoC_Architecture_Spec.md`     |
| 项目版本   | SoC V1.0                       |
| 文档状态   | Draft                          |
| CPU    | T-Head Xuantie C910MP          |
| RTL 语言 | Verilog-2001                   |
| 验证语言   | SystemVerilog / UVM            |
| 目标平台   | FPGA / RTL Simulation          |
| DDR    | V1.0 不集成，V2.0 扩展               |

***

## 1. 文档目的

本文档用于定义个人 SoC 项目的总体架构、功能模块划分、总线连接关系、地址空间、中断、时钟复位、存储系统以及系统集成约束。

本文档作为后续设计和验证工作的共同依据，主要面向：

1. SoC Top-level 架构设计。

2. CPU Subsystem 集成。

3. AXI Interconnect 设计。

4. Memory Subsystem 设计。

5. DMA 设计与集成。

6. APB Peripheral Subsystem 设计。

7. Clock & Reset Subsystem 设计。

8. SoC System Verification 计划制定。

本文档不定义各 IP 内部微架构和所有 RTL 实现细节。具体模块的寄存器、时序、接口信号和异常处理要求，由对应的 IP Spec、Interface Spec 和 Verification Plan 进一步定义。

## 2. 项目总体目标

### 2.1 项目定位

本项目定位为一个基于玄铁 C910MP 处理器的中小规模 SoC 集成与验证项目。

项目重点不是重新设计 CPU，而是围绕成熟 CPU IP，完成完整 SoC 系统的集成、互联、存储、外设、中断、DMA 和系统级验证。

项目希望覆盖以下能力：

* CPU IP 集成及启动调试。

* AXI4 多主设备、多从设备互联。

* AXI Outstanding Transaction 管理。

* AXI 与 APB 总线桥接。

* Boot ROM 和 SRAM 子系统。

* DMA 数据搬运。

* Cache 与 DMA 的数据一致性管理。

* PLIC / CLINT 中断系统。

* Clock / Reset 系统管理。

* SoC 级 UVM 验证。

### 2.2 版本规划

| 功能                | V1.0         | V2.0         |
| ----------------- | ------------ | ------------ |
| C910MP CPU        | 支持           | 支持           |
| 双核架构              | 支持           | 支持           |
| AXI4 Interconnect | 支持           | 扩展           |
| Boot ROM          | 支持           | 支持           |
| System SRAM       | 支持           | 支持           |
| AXI-to-APB        | 支持           | 支持           |
| DMA               | 支持           | 扩展           |
| UART              | 支持           | 支持           |
| GPIO              | 支持           | 支持           |
| Timer             | 支持           | 支持           |
| Watchdog          | 支持           | 支持           |
| PLIC / CLINT      | 使用 C910 内部实现 | 使用 C910 内部实现 |
| DDR Controller    | 不支持          | 规划集成         |
| DDR PHY           | 不支持          | 规划集成         |
| DDR Memory        | 不支持          | 规划集成         |

V1.0 的首要目标是完成完整系统启动和基本功能验证，而不是追求最高性能。

V1.0 暂时不集成 DDR。系统运行所需的代码、数据和 DMA Buffer 均放置在片上 ROM / SRAM 中。

> **当前实现状态（2026-12-31 更新，以 `04_RTL/soc_top/soc_top.v` 为准）**
>
> 当前 RTL 已完成最小可运行 SoC 集成：C910MP CPU Subsystem（Core 0 运行，Core 1 复位保持；PLIC/CLINT 使用 C910 内部实现）、AXI Interconnect（1 Master → 4 Slave）、Boot ROM、System SRAM、AXI→AHB→APB 桥、**Timer（复用既有 APB Timer IP `04_RTL/peripheral/timer.v`，4 通道，APB 槽位 `0x1001_1000`）**，以及 `clk_rst_gen` 单时钟/复位生成。
>
> DMA、UART、GPIO、Watchdog、DMA_REG、SYS_CTRL、双核 SMP 尚未集成（早期规划，`04_RTL/dma` 为空占位）；DDR 不集成。早期规划的“自研 GPT”已裁剪，Timer 规格见 `02_IP_Specification/Peripheral/Timer/Timer_IP_Spec.md` V1.0。

## 3. SoC 总体架构

### 3.1 总体架构图

```
                         +-------------------------+
                         |        SoC Top          |
                         |                         |
                         |  +-------------------+  |
                         |  |    C910MP CPU     |  |
                         |  |                   |  |
                         |  |  +-------------+  |  |
                         |  |  |   Core 0    |  |  |
                         |  |  +-------------+  |  |
                         |  |  |   Core 1    |  |  |
                         |  |  +-------------+  |  |
                         |  |                   |  |
                         |  |  L1 I/D Cache     |  |
                         |  |  L2 Cache         |  |
                         |  |  PLIC / CLINT     |  |
                         |  |  AXI Master IF    |  |
                         |  +---------+---------+  |
                         |            |            |
                         |            | AXI4       |
                         |            |            |
                         |  +---------v---------+  |
                         |  |  AXI Interconnect |  |
                         |  |                   |  |
                         |  |  M0: C910MP       |  |
                         |  |  M1: DMA          |  |
                         |  +---+----+----+-----+  |
                         |      |    |    |        |
                         |      |    |    |        |
                         |  +---v+ +--v--+ +v----+ |
                         |  | ROM| | SRAM| |AXI- | |
                         |  |    | |     | | APB | |
                         |  +----+ +-----+ +--+--+ |
                         |                        |
                         |                  APB Bus|
                         |                        |
                         |        +---------------+
                         |        |
                         |  +-----v-----+
                         |  | APB       |
                         |  | Peripheral|
                         |  | Subsystem |
                         |  +--+--+--+--+
                         |     |  |  |
                         |   UART GPIO Timer
                         |     |  |  |
                         |    WDT DMA_REG
                         |                        |
                         |  +------------------+  |
                         |  | Clock / Reset    |  |
                         |  | System Control   |  |
                         |  +------------------+  |
                         +-------------------------+
```
![8d9308bf5fbe1f24a19aef3e41a9d208.png](./8d9308bf5fbe1f24a19aef3e41a9d208.png "8d9308bf5fbe1f24a19aef3e41a9d208.png")
说明：

1. C910MP 作为系统主 CPU。

2. DMA 作为独立 AXI Master。

3. C910MP 与 DMA 通过 AXI Interconnect 访问系统资源。

4. Boot ROM 和 System SRAM 作为 AXI Slave。

5. APB 外设通过 AXI-to-APB Bridge 接入系统。

6. PLIC / CLINT 使用 C910MP 内部实现，不额外重复设计一套外部控制器。

7. UART、GPIO、Timer、Watchdog 等外设产生的中断接入 C910MP 的外部中断输入。

8. Clock / Reset Subsystem 负责各模块时钟和复位管理。

### 3.2 模块划分

| 子系统        | 模块               | 主要职责        |
| ---------- | ---------------- | ----------- |
| CPU        | C910MP           | 指令执行、系统控制   |
| Bus        | AXI Interconnect | 主从设备互联      |
| Bus        | AXI Decoder      | 地址译码        |
| Bus        | AXI Arbiter      | 多主设备仲裁      |
| Bus        | AXI Router       | 响应路由和 ID 管理 |
| Bus        | AXI-to-APB       | 总线协议转换      |
| Memory     | Boot ROM         | 系统启动代码存储    |
| Memory     | SRAM Controller  | 片上 SRAM 访问  |
| DMA        | DMA Controller   | 数据搬运控制      |
| DMA        | DMA AXI Master   | DMA 总线访问    |
| Peripheral | UART             | 串口通信        |
| Peripheral | GPIO             | 通用输入输出      |
| Peripheral | Timer（APB Timer，复用 `04_RTL/peripheral/timer.v`） | 4 通道 32-bit 定时/计数（当前已集成） |
| Peripheral | Watchdog         | 系统监控        |
| System     | SYS\_CTRL        | 系统配置和状态     |
| System     | Clock Control    | 时钟控制        |
| System     | Reset Control    | 复位控制        |

说明：当前已集成的模块为 C910MP、AXI Interconnect、Boot ROM、System SRAM、AXI-to-APB Bridge、APB Timer 以及 Clock/Reset（`clk_rst_gen`）；DMA、UART、GPIO、Watchdog、SYS_CTRL 为早期规划项，当前 RTL 未实例化。

## 4. CPU Subsystem

### 4.1 CPU 选型

本项目采用玄铁 C910MP 作为 CPU Subsystem。

依据《玄铁 C910 用户手册》，C910MP 的基本配置如下：

| 项目                    | 配置        |
| --------------------- | --------- |
| CPU Core 数量           | 2         |
| L1 I-Cache            | 每核 64KB   |
| L1 D-Cache            | 每核 64KB   |
| L2 Cache              | 1MB       |
| AXI Master Data Width | 128bit    |
| AXI Address Width     | 40bit     |
| AXI ID Width          | 8bit      |
| 外部中断输入                | 144 路     |
| 总线协议                  | AMBA AXI4 |

其中，AXI 地址宽度、ID 宽度及具体顶层端口连接，需要在取得实际 RTL 后进一步核对。

### 4.2 CPU 内部组成

C910MP 内部主要包含：

* Core 0。

* Core 1。

* L1 Instruction Cache。

* L1 Data Cache。

* L2 Cache。

* Cache Coherence 相关逻辑。

* CPU Interconnect / CIU。

* AXI Master Interface。

* PLIC。

* CLINT。

* Timer 相关逻辑。

C910MP 内部已经集成 PLIC 和 CLINT，因此 SoC 不再额外实例化独立的 PLIC / CLINT IP。

### 4.3 双核启动策略

V1.0 采用双核架构，但分阶段完成双核启动。

初期 Bring-up：

1. 系统复位。

2. Core 0 释放复位。

3. Core 0 从 Boot ROM 执行启动代码。

4. 初始化 SRAM 和系统基础设施。

5. Core 1 保持复位或进入受控等待状态，具体方式根据 C910 RTL 的启动机制确定。

后续双核 Bring-up：

1. Core 0 初始化共享资源。

2. Core 0 配置 Core 1 所需的启动信息。

3. 按 C910 支持的启动机制释放 Core 1。

4. Core 1 从指定启动入口执行。

5. 验证双核共享内存访问及核间软件中断。

注意：Core 1 的复位控制和启动方式不能仅凭架构假设实现，必须以 C910 集成资料及实际 RTL 为准。

### 4.4 CPU AXI Master 接口

C910MP 通过 AXI Master Interface 访问外部 SoC 资源。

接口基线：

| 信号属性             | 配置                  |
| ---------------- | ------------------- |
| Address          | 40bit               |
| Data             | 128bit              |
| ID               | 8bit                |
| Protocol         | AXI4                |
| Read / Write     | 独立通道                |
| Burst            | 支持 INCR、WRAP        |
| Transfer Length  | 支持 1 或 4 transfers  |
| Transfer Size    | 支持 1、2、4、8、16 bytes |
| Exclusive Access | 支持                  |

C910MP AXI Master 具有特定的 AXI 传输子集，不能简单假设其支持所有 AXI4 传输形式。

根据用户手册：

* ARLEN / AWLEN 为 2bit。

* 支持的 Burst 类型为 INCR 和 WRAP。

* 支持的传输长度为 1 或 4。

* 支持 Exclusive Access。

* AXI 输入输出信号采用寄存器处理以满足时序要求。

AXI Interconnect 必须兼容 C910 实际发出的传输形式，同时遵守 AXI 通用协议。

### 4.5 Outstanding Transaction

根据 C910 用户手册，C910MP 的 Outstanding 能力为：

| 项目                       | 能力          |
| ------------------------ | ----------- |
| Read Issuing Capability  | 8n + 28     |
| Write Issuing Capability | 8n + 32     |
| n                        | CPU Core 数量 |

具体说明：

* 每个 Core 最多发出 8 个 Non-cacheable / Device Read 请求。

* 全局最多存在 28 个 Cacheable Read 请求。

* 每个 Core 最多发出 8 个 Non-cacheable / Device Write 请求。

* 全局最多存在 32 个 Cacheable Write 请求。

本项目使用双核配置时，理论能力上限按上述公式计算。

AXI Interconnect 需要考虑：

1. 多笔 Read Outstanding。

2. 多笔 Write Outstanding。

3. 不同 ID 的请求管理。

4. 同一 ID 的响应顺序要求。

5. 不同 ID 的响应路由。

6. Read / Write 独立通道。

7. Slave Backpressure。

8. Transaction Buffer 管理。

注意：C910 用户手册说明特定 ARID / AWID 编码可能随处理器版本变化。因此，SoC Interconnect 不应依赖固定 ID 编码进行功能判断，而应按照 AXI 通用协议管理事务。

## 5. AXI Interconnect

### 5.1 设计目标

AXI Interconnect 是 SoC 内部主要互联模块，负责 CPU、DMA 与各 AXI Slave 之间的数据传输。

V1.0 采用：

* 2 个 AXI Master。

* 4 个 AXI Slave。

### 5.2 Master 规划

| Master | 来源     | 主要用途        |
| ------ | ------ | ----------- |
| M0     | C910MP | CPU 指令和数据访问 |
| M1     | DMA    | 系统内存数据搬运    |

C910MP 接口参数以实际 RTL 为准。

DMA 接口由项目自研，建议统一采用：

* Address：40bit。

* Data：128bit。

* ID：8bit。

这样可以减少 Interconnect 内部的数据位宽适配逻辑。

### 5.3 Slave 规划

| Slave | 目标模块              | 访问类型                |
| ----- | ----------------- | ------------------- |
| S0    | Boot ROM          | Read / Write Policy |
| S1    | System SRAM       | Read / Write        |
| S2    | AXI-to-APB Bridge | MMIO                |
| S3    | Default Slave     | Invalid Address     |

Boot ROM 是否允许写入，由其实际实现决定；通常只提供只读访问。

### 5.4 AXI Interconnect 内部结构

建议拆分为以下模块：

```
axi_interconnect
|
+-- axi_addr_decoder
|
+-- axi_read_arbiter
|
+-- axi_write_arbiter
|
+-- axi_read_router
|
+-- axi_write_router
|
+-- axi_id_manager
|
+-- axi_default_slave
```

主要功能：

**Address Decoder**

* 根据地址识别目标 Slave。

* 支持地址窗口配置。

* 检查非法地址。

* 将请求路由到对应 Slave。

**Read Arbiter**

* 对多个 Master 的 AR 请求进行仲裁。

* 保证请求握手正确。

* 支持不同 Master 的连续请求。

* 处理 Slave Backpressure。

**Write Arbiter**

* 对多个 Master 的 AW 请求进行仲裁。

* 管理 AW 与 W 通道之间的关联关系。

* 防止不同 Master 的写数据交叉。

* 保证 B 响应返回正确 Master。

**Response Router**

* 根据事务来源和 ID 信息路由 R / B 响应。

* 支持多个 Outstanding Transaction。

* 保证同一事务响应正确返回。

* 防止不同 Master 的事务混淆。

**Default Slave**

* 响应未映射地址。

* 根据 AXI 协议返回错误响应。

* 防止非法地址访问导致总线永久等待。

### 5.5 开发策略

初期可以限制 Interconnect 的 Outstanding 数量，以降低系统 Bring-up 难度。

但该限制只用于早期验证，不作为最终架构能力。

后续逐步增加：

1. 单笔 Outstanding。

2. 多笔 Outstanding。

3. 多 ID 并发。

4. 多 Master 并发。

5. Read / Write 并发。

6. Backpressure 随机测试。

最终 Transaction Buffer 深度应结合 C910 实际发起能力、DMA 配置以及系统资源预算确定。

## 6. Memory Subsystem

### 6.1 存储器规划

V1.0 采用片上存储器：

| Memory      | 容量    | 起始地址         | 结束地址         |
| ----------- | ----- | ------------ | ------------ |
| Boot ROM    | 64KB  | 0x0000\_0000 | 0x0000\_FFFF |
| System SRAM | 256KB | 0x1000\_0000 | 0x1003\_FFFF |

以上容量和地址属于项目初始规划，不是 C910 用户手册规定的固定配置。

### 6.2 Boot ROM

Boot ROM 用于保存系统启动代码。

主要功能：

* CPU Reset 后提供启动指令。

* 初始化基础系统环境。

* 配置必要的 CPU 和系统控制寄存器。

* 初始化 SRAM。

* 初始化 UART。

* 启动主程序。

* 为后续 Core 1 启动提供基础环境。

接口：

* AXI Slave。

* 128bit Data Bus。

* 40bit Address Bus。

* 16bit Write Strobe（接口是否接收写操作由实现策略决定）。

Boot ROM 采用只读策略时，写访问应按照定义好的错误处理策略响应。

### 6.3 System SRAM

System SRAM 是 V1.0 主要运行内存。

主要功能：

* 存放运行时程序数据。

* 存放堆栈。

* 存放全局变量。

* 存放 DMA Buffer。

* 存放 CPU 与 DMA 之间的数据交换区域。

建议配置：

| 属性             | 配置           |
| -------------- | ------------ |
| 容量             | 256KB        |
| AXI Data Width | 128bit       |
| Address Width  | 40bit        |
| Write Strobe   | 16bit        |
| Access         | Read / Write |

SRAM Controller 需要正确处理：

* Byte Access。

* Halfword Access。

* Word Access。

* Doubleword Access。

* 128bit 数据访问。

* 非对齐访问策略。

* WSTRB。

* Burst。

* Read Response。

* Write Response。

* Backpressure。

具体是否支持非对齐访问以及跨边界访问，应在 SRAM IP Spec 中定义。

### 6.4 DDR 预留空间

V1.0 不实例化 DDR Controller。

为 V2.0 预留以下地址窗口：

| Memory | 起始地址         | 结束地址         | 规划容量 |
| ------ | ------------ | ------------ | ---- |
| DDR    | 0x8000\_0000 | 0xBFFF\_FFFF | 1GB  |

该地址窗口仅为系统规划，不代表 V1.0 已具备 DDR 访问能力。

后续 DDR Subsystem 规划包括：

* DDR Controller。

* DDR PHY。

* DDR Calibration。

* DDR Initialization。

* AXI-to-DDR Interface。

* DDR Memory Model。

* DDR UVM Verification Environment。

## 7. DMA Subsystem

### 7.1 设计目标

DMA 用于在系统存储器之间进行数据搬运，降低 CPU 参与数据复制的开销。

V1.0 先实现 Memory-to-Memory DMA。

暂不实现外设流式 DMA。

### 7.2 DMA 内部结构

```
dma_top
|
+-- dma_reg
|
+-- dma_ctrl
|
+-- dma_addr_gen
|
+-- dma_axi_master
|
+-- dma_status
```

### 7.3 DMA 功能

支持：

* DMA Enable。

* DMA Start。

* Source Address。

* Destination Address。

* Transfer Length。

* Transfer Done。

* Transfer Error。

* DMA Interrupt。

建议 V1.0 支持：

* 128bit AXI Data Width。

* 可配置传输长度。

* 连续地址搬运。

* Byte / Word / Burst 级数据处理。

* 合理的地址对齐检查。

* AXI Read / Write Response Error 处理。

### 7.4 DMA 工作流程

```
CPU Configure DMA Registers
          |
          v
     DMA Start
          |
          v
   DMA Read Request
          |
          v
     Read Source
          |
          v
    DMA Write Request
          |
          v
  Write Destination
          |
          v
  Update Transfer Count
          |
          v
   Transfer Complete?
       /       \
     No         Yes
     |           |
     v           v
  Continue    Set DONE
                 |
                 v
             Generate IRQ
```

### 7.5 DMA 与 Cache 一致性

C910MP 内部具有 L1 / L2 Cache，而 DMA 作为独立 AXI Master 访问系统存储器。

不能默认 DMA 与 CPU Cache 自动保持一致。

V1.0 必须定义 DMA Buffer 的 Cache 管理策略。

建议采用以下方式：

1. 在 SRAM 中预留 DMA Buffer 区域。

2. 软件将 DMA Buffer 配置为 Non-cacheable，或者使用 C910 支持的 Cache Maintenance 操作。

3. DMA 读取 CPU 写入的数据前，确保相关 Cache 数据已按要求写回。

4. DMA 写入完成后，CPU 读取数据前执行必要的 Cache Invalidate。

5. 通过 CPU / DMA 协同测试验证数据一致性。

是否存在可直接使用的硬件一致性接口，需要进一步检查 OpenC910 RTL 和集成资料。

## 8. APB Peripheral Subsystem

### 8.1 总体架构

APB 外设通过 AXI-to-APB Bridge 接入系统。

```
              AXI Interconnect
                     |
                     |
              AXI-to-APB
                     |
                  APB Bus
                     |
       +-------------+-------------+
       |             |             |
      UART          GPIO          Timer
       |             |             |
      WDT          DMA_REG       SYS_CTRL
```

### 8.2 APB 外设列表

| 外设        | 主要功能      |
| --------- | --------- |
| UART      | 串口收发      |
| GPIO      | 通用输入输出    |
| Timer     | 定时和计数     |
| Watchdog  | 看门狗       |
| DMA\_REG  | DMA 控制寄存器 |
| SYS\_CTRL | 系统配置和状态   |

V1.0 暂不强制加入 SPI / I2C，可在后续版本扩展。

### 8.3 AXI-to-APB Bridge

AXI-to-APB Bridge 负责将 AXI MMIO 访问转换为 APB 访问。

需要处理：

* AXI Read Address Channel。

* AXI Read Data Channel。

* AXI Write Address Channel。

* AXI Write Data Channel。

* AXI Write Response Channel。

* APB Setup Phase。

* APB Access Phase。

* PREADY。

* PSLVERR。

* PSTRB。

* PADDR。

* PWDATA。

* PRDATA。

### 8.4 数据位宽转换

CPU AXI Data Width 为 128bit，而 APB 外设建议采用 32bit 数据接口。

因此 Bridge 需要完成：

1. 根据 AXI SIZE 和地址低位识别访问宽度。

2. 根据地址低位选择正确的 32bit 数据 Lane。

3. 将 AXI WSTRB 转换为对应 APB PSTRB。

4. 对读数据选择正确的 32bit Lane。

5. 将 APB 返回结果转换成 AXI RDATA。

6. 正确生成 AXI RRESP / BRESP。

V1.0 的 MMIO 访问策略建议先限定为 Single-beat 访问。

对于不支持的 MMIO Burst，需要定义统一的错误响应策略。

不能简单忽略不支持的事务，否则可能导致 CPU 等待超时或系统异常。

### 8.5 APB 地址规划

| 外设 | Base Address | Address Range | 状态 |
| --- | --- | --- | --- |
| APB Peripheral 总窗口 | 0x1000\_0000 | 0x1000\_0000–0x1FFF\_FFFF | Supported |
| Timer（APB Timer） | 0x1001\_1000 | 0x1001\_1000–0x1001\_1FFF | Supported（复用 `04_RTL/peripheral/timer.v`，APB 桥 PS2 槽位） |
| Completion Mailbox | 0x1001\_6000 | 0x1001\_6000–0x1001\_6FFF | Supported（`04_RTL/peripheral/soc_mailbox.v`，APB 桥 PS3 槽位；+0x00 完成记录 / +0x04 cfg / +0x08 seed） |
| UART | - | 早期规划 0x4000\_0000 起 | Not Integrated（当前 RTL 未实例化） |
| GPIO | - | 早期规划 0x4000\_1000 起 | Not Integrated |
| Watchdog | - | 早期规划 0x4000\_3000 起 | Not Integrated |
| DMA\_REG | - | 早期规划 0x4000\_4000 起 | Not Integrated |
| SYS\_CTRL | - | 早期规划 0x4000\_5000 起 | Not Integrated |

说明：当前 APB 外设统一窗口更新为 `0x1000_0000–0x1FFF_FFFF`（AXI→AHB→APB），连接 Timer（PS2）和验证用完成记录 mailbox（PS3）；Timer 寄存器相对偏移见 `02_IP_Specification/Peripheral/Timer/Timer_IP_Spec.md` 与 `03_Register_Specification/Register_Spec/Timer_V1.0_Register_Form.xlsx`。Mailbox 由 `tb_top` 通过后门写入 cfg/seed（test_id/epoch/scenario/seed），固件读取配置并在退出/失败时写入 32-bit 完成记录（magic/test_id/epoch/status/version），UVM `soc_status_monitor` 通过 AXI 写事务观测校验。APB 桥（`apb_bridge.v`）保留 PS1/PS4–PS7 槽位，未连接外设（PRDATA 返回 0）。其余外设为早期规划，待后续集成时统一分配地址。

### 8.6 外设中断

| Interrupt Source | 说明 | 当前状态 |
| --- | --- | --- |
| Timer IRQ[3:0] | APB Timer 4 通道中断（高有效电平） | Supported：映射到 PLIC source 18..21（Ch1=18, Ch2=19, Ch3=20, Ch4=21） |
| UART IRQ | UART 中断 | Not Integrated |
| GPIO IRQ | GPIO 中断 | Not Integrated |
| WDT IRQ | Watchdog 中断 | Not Integrated |
| DMA IRQ | DMA 完成或错误中断 | Not Integrated |

当前中断路径：`timer.timer_int[3:0]` → `irq_concentrator` → `cpu_sub_system_axi.xx_intc_vld[5:2]` → openC910 `pad_plic_int_vld[2..5]` → PLIC source 18..21（openC910 中 `pad_plic_int_vld[i]` 对应 PLIC source `16+i`，bit2 → 18）。其余外部中断输入接 0。

## 9. Interrupt Subsystem

### 9.1 中断控制架构

C910MP 内部已经集成 PLIC 和 CLINT。

本项目使用 C910MP 内部中断控制器，不重复实例化外部 PLIC / CLINT。

中断来源分为：

| 中断类型                          | 来源                        |
| ----------------------------- | ------------------------- |
| Machine Software Interrupt    | CLINT                     |
| Supervisor Software Interrupt | CLINT                     |
| Timer Interrupt               | CLINT / C910 内部 Timer 机制  |
| External Interrupt            | 当前仅 APB Timer IRQ[3:0]（PLIC source 18..21）；UART/GPIO/DMA/WDT 未集成 |

### 9.2 PLIC

C910MP 用户手册定义了 144 路外部中断输入。

PLIC 主要负责：

* 外部中断接收。

* Pending 管理。

* Priority 管理。

* Enable 管理。

* Threshold 管理。

* Interrupt Claim。

* Interrupt Complete。

PLIC 需要验证：

1. 单路中断。

2. 多路同时中断。

3. 中断优先级。

4. 中断屏蔽。

5. 中断 Pending。

6. Claim / Complete。

7. Pulse 中断。

8. Level 中断。

9. 多核中断响应。

C910 PLIC 支持多个 Core 对同一个中断源进行配置，但多个 Core 同时 Claim 时，只有第一个成功获取真正的中断 ID，其余 Core 获取 ID=0。

### 9.3 CLINT

CLINT 主要负责软件中断和定时器中断。

C910MP 用户手册列出了：

* MSIP0 / MSIP1。

* SSIP0 / SSIP1。

* Timer Interrupt 相关寄存器。

主要验证：

* Core 0 Software Interrupt。

* Core 1 Software Interrupt。

* Core 0 Timer Interrupt。

* Core 1 Timer Interrupt。

* 中断清除。

* 中断屏蔽。

* 多核软件中断。

C910 内部 CLINT 的地址映射和寄存器定义以用户手册及实际集成配置为准，不使用旧版 SoC 方案中的外部 CLINT 地址规划。

## 10. Clock Subsystem

### 10.1 时钟规划

V1.0 初期尽量简化时钟结构，但不将所有时钟域强行视为同一时钟域。

当前实现（`04_RTL/crg/clk_rst_gen.v`）：

| 时钟/复位信号 | 用途 | 说明 |
| --- | --- | --- |
| `i_pad_clk` | SoC 顶层输入时钟 | 频率由系统集成/仿真 TB 决定（当前仿真 TB 使用 100 MHz，10 ns 周期） |
| `per_clk` | AXI Interconnect / Boot ROM / System SRAM / AXI→AHB→APB / Timer | 由 `i_pad_clk` 直通（`per_clk = i_pad_clk`） |
| `pll_cpu_clk` | C910MP CPU Subsystem | 由 `i_pad_clk` 直通（`pll_cpu_clk = i_pad_clk`） |
| `cpu_rst_b` | 全局复位 | 由 `clk_rst_gen` 产生：异步断言/同步释放（2 级触发器同步） |
| JTAG Clock | Debug / JTAG | 当前 `soc_top` 中 `pad_had_jtg_tclk/tdi/tms/trst_b` Tie-off 为 0（未连接 JTAG） |

当前最小集成为**单一时钟域**（`per_clk` 与 `pll_cpu_clk` 同源同频），无 CDC 路径；后续如引入 CPU/总线不同频率或独立 JTAG 时钟，再按 CDC 要求处理。

### 10.2 时钟设计要求

* 时钟来源清晰。

* 时钟使能满足 IP 要求。

* 不允许在普通组合逻辑中随意生成时钟。

* 跨时钟域信号必须进行 CDC 处理。

* 异步复位释放必须满足各时钟域要求。

* JTAG 时钟独立处理。

具体 C910 时钟端口和频率关系，以实际 RTL 及集成资料为准。

## 11. Reset Subsystem

### 11.1 复位规划

系统复位由 Reset Control 统一管理。

主要复位对象：

* C910MP CPU。

* Core 0。

* Core 1。

* AXI Interconnect。

* DMA。

* SRAM Controller。

* APB Bridge。

* APB Peripheral。

* SYS\_CTRL。

### 11.2 复位设计要求

1. 系统复位时，各模块进入已知状态。

2. 复位释放顺序满足 C910 要求。

3. 不同 Clock Domain 的复位释放分别同步。

4. AXI 接口在复位期间不得产生非法握手。

5. DMA 复位后停止数据搬运。

6. APB 外设复位后寄存器回到默认值。

7. CPU Reset Vector 与 Boot ROM 地址一致。

C910MP 具有多个复位相关接口，不能将其简单合并为一个普通复位信号。

实际复位端口、复位极性、复位时序和 Core 启动控制必须根据 OpenC910 RTL 与集成资料确定。

## 12. Address Map

### 12.1 系统地址空间

| Module | Base Address | End Address | Size | 状态/说明 |
| --- | --- | --- | --- | --- |
| Boot ROM | 0x0000\_0000 | 0x0003\_FFFF | 256 KB | Supported：`axi_rom128`（只读），复位入口 0x0 |
| System SRAM | 0x0004\_0000 | 0x0FFF\_FFFF | 256 MB 窗口（RAM 模型 32 MB） | Supported：`axi_slave128` + `f_spsram_large`；数据段 0x40000，栈 0xee000 |
| APB Peripheral | 0x1000\_0000 | 0x1FFF\_FFFF | 256 MB | Supported：AXI→AHB→APB |
| └ Timer (APB) | 0x1001\_1000 | 0x1001\_1FFF | 4 KB | Supported：复用 APB Timer IP（PS2） |
| AXI Error Slave | 0x2000\_0000 | 0xFF\_FFFF\_FFFF | 40-bit 未映射空间 | Supported：`axi_err128` 返回错误响应 |
| CPU Internal APB (PLIC/CLINT/SYSIO) | 0xB000\_0000 | 0xB7FF\_FFFF | 128 MB | Supported（C910 内部 APB，不经 AXI Interconnect；`pad_cpu_apb_base`） |
| DDR Reserved | - | - | - | V2.0 规划，当前不集成（地址落在 AXI ERR 窗口内） |

注意：

1. 上表为当前最小集成（`04_RTL/soc_top/soc_top.v`）的实际地址映射，由 `axi_interconnect128` 4 个窗口与 AHB/APB 译码决定。

2. DDR 仅 V2.0 规划，V1.0 不集成；早期规划的外设（UART/GPIO/DMA 等）当前未实例化。

3. C910 内部 PLIC/CLINT/SYSIO 寄存器通过 CPU 内部 APB 访问，基址 `pad_cpu_apb_base = 0xB000_0000`，不经过外部 AXI Interconnect；其地址与外部 ERR 窗口数值上重叠但属于不同总线空间。

4. 对未映射地址访问由 `axi_err128` 返回错误响应，不会挂死总线。

5. 所有地址窗口不得重叠（不同总线空间除外）；新增外设必须避免与上述窗口冲突。


### 12.2 地址属性

建议软件和系统集成阶段明确以下区域的内存属性：

| 区域               | 建议属性                                |
| ---------------- | ----------------------------------- |
| Boot ROM         | Normal / Read Only                  |
| System SRAM 普通区域 | Normal Memory                       |
| DMA Buffer       | Non-cacheable 或配合 Cache Maintenance |
| APB MMIO         | Device / Non-cacheable              |
| DDR Reserved     | V2.0 再定义                            |

具体属性配置需要遵循 C910 的内存模型、MMU 和 Cache 机制。

## 13. System Control

> 当前实现状态：最小集成未实例化 SYS\_CTRL（无对应 RTL），本章为后续规划内容。

SYS\_CTRL 负责系统级配置和状态管理。

建议包含：

* Chip ID。

* SoC Version。

* System Status。

* Reset Status。

* Clock Enable。

* Core 1 Startup Control。

* DMA Status。

* Interrupt Status（如有需要）。

* Software Reset Control。

寄存器地址和字段由独立 SYS\_CTRL IP Spec 定义。

注意：Core 1 启动控制寄存器的设计必须与 C910 实际复位和启动机制匹配，不能自行假设某个寄存器即可释放 Core 1。

## 14. Debug Subsystem

V1.0 需要保留 C910MP 的 Debug / JTAG 集成能力。

主要目标：

* 支持基础 Debug 接口连接。

* 能够观察 CPU 启动情况。

* 能够辅助定位 CPU 异常。

* 能够配合仿真环境进行调试。

具体 JTAG 端口、Debug Module、Debug ROM 和调试访问路径以 OpenC910 RTL 为准。

## 15. 软件启动流程

### 15.1 系统启动流程

```
       Power On
           |
           v
      System Reset
           |
           v
      Reset Release
           |
           v
       Core 0 Start
           |
           v
      Fetch Boot ROM
           |
           v
    Initialize CPU State
           |
           v
      Initialize SRAM
           |
           v
    Initialize SYS_CTRL
           |
           v
       Initialize UART
           |
           v
       Main Program
           |
           v
     DMA / Peripheral Test
           |
           v
      Interrupt Test
           |
           v
       System PASS
```

### 15.2 第一阶段启动目标

初期只要求 Core 0 成功启动。

最小启动测试：

1. CPU 从 Boot ROM 正确取指。

2. 执行简单 RV64 指令。

3. 完成基本算术运算。

4. 访问 SRAM。

5. 访问 SYS\_CTRL。

6. 初始化 UART。

7. 输出启动信息。

8. 输出 PASS。

### 15.3 第二阶段启动目标

完成 Core 1 启动：

* Core 0 初始化共享资源。

* Core 1 正确启动。

* 双核共享 SRAM。

* 双核软件中断。

* 双核同步。

* 双核并发访问。

## 16. SoC 级功能验证范围

### 16.1 CPU Bring-up

* Reset。

* Boot ROM Fetch。

* Instruction Execution。

* SRAM Read / Write。

* UART Access。

* Core 0 Startup。

* Core 1 Startup。

### 16.2 AXI Interconnect

* Address Decode。

* Read Transaction。

* Write Transaction。

* Read / Write Concurrent。

* Multiple Outstanding。

* Multiple ID。

* Multiple Master。

* Arbitration。

* Backpressure。

* Response Routing。

* Invalid Address。

* Slave Error Response。

### 16.3 Memory

* ROM Read。

* ROM Write Policy。

* SRAM Read / Write。

* Byte Enable。

* Different Transfer Size。

* Burst。

* Address Boundary。

* Backpressure。

* Reset Behavior。

### 16.4 DMA

* DMA Basic Transfer。

* Different Transfer Length。

* Source / Destination Address。

* Address Alignment。

* DMA Interrupt。

* DMA Error。

* DMA Reset。

* DMA Backpressure。

* CPU / DMA Data Consistency。

### 16.5 APB

* APB Read。

* APB Write。

* APB Wait State。

* APB Error。

* AXI-to-APB Data Width Conversion。

* PSTRB Conversion。

* Invalid Address。

### 16.6 Peripheral

* UART TX / RX。

* GPIO Input / Output。

* Timer Count。

* Timer Interrupt。

* Watchdog Timeout。

* DMA Register Access。

* SYS\_CTRL Register Access。

> 当前实现状态：Timer（复用 APB Timer IP）的计数/中断已实现并通过 UVM 验证；UART/GPIO/Watchdog/DMA_REG/SYS_CTRL 当前未集成。

### 16.7 Interrupt

* PLIC Pending。

* PLIC Priority。

* PLIC Enable。

* PLIC Claim / Complete。

* Pulse Interrupt。

* Level Interrupt。

* CLINT Software Interrupt。

* CLINT Timer Interrupt。

* Multi-core Interrupt。

### 16.8 Clock / Reset

* Power-on Reset。

* CPU Reset。

* Core 0 Reset。

* Core 1 Reset。

* Peripheral Reset。

* Reset During Transaction。

* Clock Enable。

* Clock Domain Crossing。

## 17. RTL 工程目录规划

自研 RTL 使用 Verilog-2001，文件后缀 `.v`。

UVM 验证环境使用 SystemVerilog，文件后缀 `.sv`。

第三方 OpenC910 RTL 保留原始代码，不直接修改其内部实现。

```
目录规划参考RISC-V_SoC_18_Month_Detailed_Plan.md
```

## 18. 设计约束与待确认事项

以下内容尚不能仅凭 C910 用户手册确定，必须在后续 RTL 集成阶段确认。

| 编号      | 待确认事项                      | 确认依据           |
| ------- | -------------------------- | -------------- |
| TBD-001 | OpenC910 顶层模块名称和完整端口       | 官方 RTL         |
| TBD-002 | C910 AXI Master 实际端口定义     | 官方 RTL         |
| TBD-003 | AXI ARLEN / AWLEN 实际位宽     | 官方 RTL         |
| TBD-004 | C910 内部地址映射                | 用户手册 / RTL     |
| TBD-005 | C910 Reset 端口及释放时序         | 集成资料 / RTL     |
| TBD-006 | Core 0 / Core 1 启动机制       | 集成资料 / RTL     |
| TBD-007 | C910 Clock 端口及频率关系         | 集成资料 / RTL     |
| TBD-008 | PLIC 外部中断端口定义              | 官方 RTL         |
| TBD-009 | PLIC 中断编号和输入配置             | 用户手册 / RTL     |
| TBD-010 | CLINT Timer 输入连接           | 集成资料 / RTL     |
| TBD-011 | C910 AXI 与 SoC AXI 的具体适配要求 | 官方 RTL         |
| TBD-012 | DMA Buffer Cache 一致性方案     | RTL / Cache 文档 |
| TBD-013 | C910 内部 APB 配置接口及基地址       | 用户手册 / RTL     |
| TBD-014 | Debug / JTAG 端口连接和 Tie-off | 官方 RTL         |
| TBD-015 | Power / DFT 相关 Tie-off     | 官方 RTL         |

在上述信息未确认之前，不应编造 C910 Wrapper 的具体端口映射或复位连接。

## 19. 开发实施顺序

本项目建议按照以下顺序推进。

| 阶段       | 工作内容                         | 阶段目标            |
| -------- | ---------------------------- | --------------- |
| Stage 0  | 获取并运行官方 OpenC910 仿真环境        | 确认 CPU 可独立运行    |
| Stage 1  | 阅读 C910 顶层 RTL               | 完成端口和参数梳理       |
| Stage 2  | 开发 C910 Wrapper              | 完成 CPU 集成       |
| Stage 3  | 开发 Boot ROM / SRAM           | CPU 能够访问存储器     |
| Stage 4  | 开发 AXI Interconnect          | 完成系统总线访问        |
| Stage 5  | 开发 AXI-to-APB                | 完成 MMIO 访问      |
| Stage 6  | 集成 UART / GPIO / Timer / WDT | 完成基础外设功能        |
| Stage 7  | 集成 DMA                       | 完成内存数据搬运        |
| Stage 8  | 集成 PLIC / CLINT              | 完成中断功能验证        |
| Stage 9  | 完成双核启动                       | 完成多核系统 Bring-up |
| Stage 10 | 建立 SoC UVM 环境                | 完成系统级验证         |

不建议在尚未明确 C910 AXI 实际接口和传输约束之前，直接开始开发完整 AXI Interconnect。

> 当前进度（2026-12-31）：Stage 0–5 已完成（最小 RTL 已集成）；Stage 6 中 Timer 已按复用 IP（`04_RTL/peripheral/timer.v`）完成，UART/GPIO/WDT 未集成；Stage 7（DMA）未集成；Stage 8 中 PLIC Timer 中断链路已联通（source 18..21）；Stage 9 双核未启用（Core 1 复位保持）；Stage 10 已建立最小 SoC UVM 验证环境（`05_Verification/`）。

## 20. V1.0 验收标准

V1.0 完成时，需要满足以下基本要求：

### CPU

* C910MP 能够正常释放复位。

* Core 0 能够从 Boot ROM 启动。

* Core 0 能够访问 SRAM。

* Core 0 能够访问 APB 外设。

* UART 能够输出启动信息。

* Core 1 能够按定义的策略启动或保持受控状态。

### Bus

* C910MP 能够通过 AXI Interconnect 访问各 Slave。

* DMA 能够通过 AXI Interconnect 访问 SRAM。

* AXI Read / Write 数据正确。

* 多 Master 仲裁正确。

* AXI Response 路由正确。

* 非法地址访问具有确定响应。

### Peripheral

* UART 基本收发正常。

* GPIO 输入输出正常。

* Timer 计数和中断正常。

* Watchdog 基本功能正常。

* DMA 寄存器能够正常访问。

### DMA

* DMA 能够完成 Memory-to-Memory 数据搬运。

* DMA 完成状态正确。

* DMA Interrupt 正常。

* CPU 与 DMA 的数据一致性策略得到验证。

### Interrupt

* 外部中断能够正确进入 C910 PLIC。

* 软件中断正常。

* 定时器中断正常。

* 中断优先级和 Claim / Complete 行为正确。

### Verification

* 主要 IP 具备独立验证环境或模块级测试。

* SoC 具备统一 UVM 验证环境。

* 基础功能测试通过。

* 关键错误场景得到覆盖。

* 回归结果可复现。

***

## 21. 文档维护原则

本文档是 SoC 架构基线，不应随着 RTL 实现随意改变。

如果出现以下情况，需要更新本文档：

1. CPU IP 发生变化。

2. AXI Master / Slave 数量发生变化。

3. 地址空间发生变化。

4. Memory 容量发生变化。

5. 中断源发生变化。

6. 时钟和复位架构发生变化。

7. DMA 功能发生变化。

8. DDR Subsystem 开始集成。

所有架构变更需要记录原因、影响模块和验证范围。

**当前实现的架构基线（2026-12-31）：C910MP（Core 0 运行 / Core 1 复位保持）+ AXI Interconnect（1M→4S）+ Boot ROM + System SRAM + AXI-to-APB + APB Timer（复用 `04_RTL/peripheral/timer.v`）+ Clock/Reset（`clk_rst_gen`）。V1.0 目标扩展（尚未集成）：UART、GPIO、Watchdog、DMA、DMA_REG、SYS_CTRL、双核 SMP；V1.0 不包含 DDR。**
