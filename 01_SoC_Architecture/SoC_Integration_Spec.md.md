# SoC Integration Specification

| 属性       | 内容                            |
| -------- | ----------------------------- |
| 文档名称     | SoC Integration Specification |
| 文件名称     | `SoC_Integration_Spec.md`     |
| 项目版本     | SoC V1.0                      |
| 文档版本     | V1.0 Draft                    |
| CPU      | T-Head Xuantie C910MP         |
| CPU Core | Dual Core                     |
| RTL 语言   | Verilog-2001                  |
| 验证语言     | SystemVerilog / UVM           |
| 目标平台     | RTL Simulation / FPGA         |
| DDR      | V1.0 不集成，V2.0 扩展              |

***

# 1. 文档目的

## 1.1 文档目标

本文档定义 SoC 各 IP 的系统级集成要求，包括：

1. IP 模块组成及连接关系。

2. AXI Master / Slave 连接关系。

3. APB Peripheral Subsystem 连接关系。

4. 时钟架构及分配策略。

5. 复位架构及复位管理要求。

6. 中断源及中断连接关系。

7. 地址空间及总线访问约束。

8. C910MP 集成约束。

9. DMA 与 CPU Cache 一致性约束。

10. SoC 集成验证要求。

本文档主要定义 IP 之间如何连接、如何协同工作，不重复定义 IP 内部微架构。

各 IP 的具体功能、寄存器、接口时序和异常行为由对应的 IP Spec、Interface Spec 和 Register Spec 定义。

## 1.2 适用范围

本文档适用于 SoC V1.0。

V1.0 集成范围：

* C910MP Dual Core

* AXI Interconnect

* Boot ROM

* System SRAM

* DMA Controller

* AXI-to-APB Bridge

* UART

* GPIO

* Timer

* Watchdog

* DMA\_REG

* SYS\_CTRL

* Clock / Reset Subsystem

* C910MP 内部 PLIC / CLINT

V1.0 不包含：

* DDR Controller

* DDR PHY

* DDR Memory

* SPI

* I2C

* 独立外部 PLIC

* 独立外部 CLINT

## 1.3 参考文档

| 文档                               | 用途                  |
| -------------------------------- | ------------------- |
| SoC\_Architecture\_Spec.md       | SoC 总体架构依据          |
| 玄铁 C910 用户手册                     | C910MP 功能及接口参考      |
| OpenC910 RTL                     | C910MP 实际端口和集成依据    |
| RTL Coding Specification         | RTL 编码规范            |
| SV\_UVM\_Coding\_Specification   | UVM 编码规范            |
| IP Specification Template        | IP Spec 编写模板        |
| Interface Specification Template | Interface Spec 编写模板 |

***

# 2. SoC 总体集成架构

## 2.1 总体架构

V1.0 SoC 采用 C910MP 双核处理器作为主 CPU，DMA 作为独立 AXI Master。

CPU 和 DMA 通过 AXI Interconnect 访问片上存储器和外设。

APB 外设通过 AXI-to-APB Bridge 接入 AXI 总线。

PLIC 和 CLINT 使用 C910MP 内部实现。

## 2.2 系统连接关系

```
                         +-----------------------------+
                         |           SoC Top           |
                         |                             |
                         |       +-------------+       |
                         |       |   C910MP    |       |
                         |       |             |       |
                         |       |   Core 0    |       |
                         |       |   Core 1    |       |
                         |       |             |       |
                         |       |  L1 / L2    |       |
                         |       |             |       |
                         |       | PLIC/CLINT  |       |
                         |       +------+------+\      |
                         |              | AXI   |      |
                         |              |       |      |
                         |       +------+-------+      |
                         |       | AXI Interconnect    |
                         |       |                     |
                         |       | M0: C910MP          |
                         |       | M1: DMA             |
                         |       +--+----+----+----+   |
                         |          |    |    |        |
                         |       +--+  +-+--+ +---+    |
                         |       |ROM| |SRAM| |APB|    |
                         |       +---+ +----+ +-+-+    |
                         |                         |   |
                         |                  +------+   |
                         |                  | AXI-APB   |
                         |                  | Bridge    |
                         |                  +------+   |
                         |                         |   |
                         |                    APB Bus  |
                         |                         |   |
                         |      +------+------+----+   |
                         |      |      |      |        |
                         |     UART   GPIO  Timer      |
                         |      |      |      |        |
                         |     WDT   DMA_REG SYS_CTRL  |
                         |                             |
                         |       Clock / Reset         |
                         +-----------------------------+
```

说明：

1. C910MP 是系统主 CPU。

2. C910MP 通过 AXI Master 接口访问系统资源。

3. DMA 通过独立 AXI Master 接口访问系统资源。

4. AXI Interconnect 负责两个 Master 到各 Slave 的事务路由。

5. Boot ROM 和 System SRAM 作为 AXI Slave。

6. APB Peripheral 通过 AXI-to-APB Bridge 接入系统。

7. DMA 控制寄存器通过 APB 访问。

8. DMA 数据通过独立 AXI Master 接口访问。

9. C910MP 内部 PLIC / CLINT 负责中断控制。

10. Clock / Reset Subsystem 负责系统时钟和复位管理。

## 2.3 IP 集成列表

| 编号     | IP                | 类型         | 数量 | 集成方式      | V1.0 状态  |
| ------ | ----------------- | ---------- | -- | --------- | -------- |
| IP-001 | C910MP            | CPU        | 1  | 第三方 IP    | Required |
| IP-002 | AXI Interconnect  | Bus        | 1  | 自研        | Required |
| IP-003 | Boot ROM          | Memory     | 1  | 自研/存储器模型  | Required |
| IP-004 | System SRAM       | Memory     | 1  | 自研/存储器模型  | Required |
| IP-005 | DMA               | DMA        | 1  | 自研        | Required |
| IP-006 | AXI-to-APB Bridge | Bus Bridge | 1  | 自研        | Required |
| IP-007 | UART              | Peripheral | 1  | 自研        | Required |
| IP-008 | GPIO              | Peripheral | 1  | 自研        | Required |
| IP-009 | Timer             | Peripheral | 1  | 自研        | Required |
| IP-010 | Watchdog          | Peripheral | 1  | 自研        | Required |
| IP-011 | DMA\_REG          | Peripheral | 1  | DMA 子模块   | Required |
| IP-012 | SYS\_CTRL         | System     | 1  | 自研        | Required |
| IP-013 | Clock Control     | System     | 1  | 自研/集成     | Required |
| IP-014 | Reset Control     | System     | 1  | 自研/集成     | Required |
| IP-015 | PLIC              | Interrupt  | 1  | C910MP 内部 | Required |
| IP-016 | CLINT             | Interrupt  | 1  | C910MP 内部 | Required |
| IP-017 | DDR Subsystem     | Memory     | 0  | V2.0 扩展   | Reserved |

***

# 3. AXI 总线集成

## 3.1 AXI Master 规划

V1.0 AXI Interconnect 包含两个逻辑 Master。

| Master | 连接模块   | 主要功能        |
| ------ | ------ | ----------- |
| M0     | C910MP | CPU 指令及数据访问 |
| M1     | DMA    | DMA 数据搬运    |

C910MP 的实际 AXI Master 端口数量、通道划分和信号定义以官方 RTL 为准。

如果 C910MP 内部提供多个独立 AXI Master 接口，需要根据实际 RTL 确定是否在 Wrapper 中进行合并或分别接入 Interconnect。

本表中的 M0 表示系统逻辑连接关系，不代表已经确认 C910MP 只有一组物理 AXI 接口。

## 3.2 AXI Slave 规划

| Slave | 连接模块              | Base Address | End Address  | 访问属性           |
| ----- | ----------------- | ------------ | ------------ | -------------- |
| S0    | Boot ROM          | 0x0000\_0000 | 0x0000\_FFFF | Read Only 策略   |
| S1    | System SRAM       | 0x1000\_0000 | 0x1003\_FFFF | Read / Write   |
| S2    | AXI-to-APB Bridge | 0x4000\_0000 | 0x400F\_FFFF | MMIO           |
| S3    | Default Slave     | 未映射区域        | 未映射区域        | Error Response |

## 3.3 AXI 参数规划

| 参数            | C910MP             | DMA           | Interconnect |
| ------------- | ------------------ | ------------- | ------------ |
| Protocol      | AXI4               | AXI4          | AXI4         |
| Address Width | 以 RTL 为准，基线 40bit  | 40bit         | 40bit        |
| Data Width    | 以 RTL 为准，基线 128bit | 128bit        | 128bit       |
| ID Width      | 以 RTL 为准，基线 8bit   | 建议 8bit       | 按实际接口适配      |
| Outstanding   | 以 C910 能力为准        | 由 DMA 设计定义    | 可配置          |
| Burst         | 以 C910 实际支持子集为准    | 由 DMA Spec 定义 | 必须兼容 Master  |

注意：

1. C910MP 的 AXI 参数不能仅依据架构文档最终定版。

2. 必须检查官方 RTL 的端口声明。

3. AXI Interconnect 不得假设所有 Master 的 ID 编码完全相同。

4. 不同 Master 的事务必须正确区分。

5. 所有响应必须返回原始事务发起方。

## 3.4 AXI 连接要求

AXI Interconnect 应完成以下连接：

* M0 AR/AW/W 请求路由。

* M0 R/B 响应路由。

* M1 AR/AW/W 请求路由。

* M1 R/B 响应路由。

* 地址译码。

* Read Arbitration。

* Write Arbitration。

* Outstanding Transaction 管理。

* ID 管理。

* Backpressure 处理。

* 非法地址处理。

必须保证：

1. AW 和 W 通道之间的事务关联正确。

2. 不同 Master 的写数据不得交叉。

3. R/B 响应不得返回错误 Master。

4. 同一事务的响应符合 AXI 协议顺序要求。

5. Slave Backpressure 不得导致请求丢失。

6. 非法地址访问必须返回确定的错误响应。

7. 复位期间不得产生非法 AXI 握手。

## 3.5 Boot ROM 访问约束

Boot ROM 接入 AXI Interconnect 的 S0。

访问要求：

* C910MP：允许读取。

* DMA：是否允许读取由 DMA 地址访问策略决定。

* 写操作：不允许修改 ROM 内容。

ROM 对写请求的具体 AXI 响应方式需要在 Boot ROM IP Spec 中定义。

## 3.6 System SRAM 访问约束

System SRAM 接入 AXI Interconnect 的 S1。

允许以下 Master 访问：

* C910MP。

* DMA。

CPU 和 DMA 可能同时访问 SRAM，因此必须考虑：

1. 多 Master 仲裁。

2. Read / Write 并发。

3. SRAM 访问延迟。

4. AXI Backpressure。

5. SRAM 读写冲突。

6. 同地址访问行为。

7. DMA 与 CPU 的数据一致性。

SRAM 的端口结构和读写冲突策略由 SRAM IP Spec 定义。

## 3.7 AXI-to-APB 访问约束

AXI-to-APB Bridge 接入 Interconnect 的 S2。

主要用于 CPU 对 APB 外设进行 MMIO 访问。

V1.0 建议：

* MMIO 采用 Single-beat 访问。

* APB 数据宽度采用 32bit。

* AXI 数据宽度基线采用 128bit。

* 不支持的 MMIO Burst 必须返回确定的错误响应。

* APB 等待状态必须正确转换为 AXI 等待行为。

DMA 默认不允许访问 APB Peripheral 地址空间。

## 3.8 Default Slave

Default Slave 接入 S3，用于处理未映射地址访问。

要求：

1. 对未映射地址返回 AXI 错误响应。

2. Read 和 Write 均需要有确定响应。

3. 不允许非法地址访问导致总线永久等待。

4. 不允许错误响应返回到其他 Master。

5. 错误响应类型在 AXI Interconnect IP Spec 中定义。

***

# 4. APB Peripheral 集成

## 4.1 APB 总线连接

APB Peripheral 通过 AXI-to-APB Bridge 接入系统。

V1.0 采用一个 APB 总线连接多个 APB Slave。

| APB Slave | 外设        | 地址范围                      |
| --------- | --------- | ------------------------- |
| P0        | UART      | 0x4000\_0000–0x4000\_0FFF |
| P1        | GPIO      | 0x4000\_1000–0x4000\_1FFF |
| P2        | Timer     | 0x4000\_2000–0x4000\_2FFF |
| P3        | Watchdog  | 0x4000\_3000–0x4000\_3FFF |
| P4        | DMA\_REG  | 0x4000\_4000–0x4000\_4FFF |
| P5        | SYS\_CTRL | 0x4000\_5000–0x4000\_5FFF |

APB Peripheral 总窗口：

`0x4000_0000–0x400F_FFFF`

其中 APB Peripheral 是父级地址窗口，P0–P5 是子地址窗口。

未分配的 APB 地址空间必须定义明确的访问行为。

## 4.2 APB Bridge 连接要求

AXI-to-APB Bridge 负责：

1. 接收 AXI MMIO 请求。

2. 解析 AXI 地址和访问属性。

3. 将 AXI 访问转换为 APB Setup / Access。

4. 生成 PSEL、PENABLE、PADDR。

5. 生成 PWRITE、PWDATA、PSTRB。

6. 接收 PREADY、PRDATA、PSLVERR。

7. 将 APB 响应转换为 AXI R/B 响应。

## 4.3 APB 外设连接关系

| 外设        | 输入接口           | 输出接口        | 中断输出      |
| --------- | -------------- | ----------- | --------- |
| UART      | APB、RX、时钟、复位   | TX、状态       | UART IRQ  |
| GPIO      | APB、GPIO Input | GPIO Output | GPIO IRQ  |
| Timer     | APB、时钟、复位      | 状态          | Timer IRQ |
| Watchdog  | APB、时钟、复位      | 状态/复位请求     | WDT IRQ   |
| DMA\_REG  | APB、DMA 状态     | DMA 控制      | 无独立 IRQ   |
| SYS\_CTRL | APB、系统状态       | 系统控制        | 暂无定义      |

说明：

1. DMA\_REG 是 DMA 控制寄存器接口，不是 DMA 数据通道。

2. DMA 数据通过 DMA AXI Master 访问。

3. Watchdog 是否能够触发系统复位，需要在 Watchdog IP Spec 和 Reset Spec 中进一步定义。

4. SYS\_CTRL 是否产生中断，V1.0 暂不作为已确定功能。

***

# 5. DMA 集成

## 5.1 DMA 连接架构

DMA 包含两个主要接口：

1. APB Slave：用于 CPU 配置 DMA。

2. AXI Master：用于 DMA 数据搬运。

连接关系：

```
                 C910MP
                    |
                    | AXI
                    |
             AXI Interconnect
                    |
                    | AXI
                    |
                DMA Master
                    |
                DMA Controller
                    |
              +-----+------+
              |            |
           DMA_CTRL     DMA_ADDR_GEN
              |
              |
          DMA_REG
              |
              | APB
              |
        AXI-to-APB Bridge
```

DMA\_REG 与 DMA Controller 之间通过内部控制信号连接。

## 5.2 DMA AXI Master

DMA 作为独立 AXI Master 接入 AXI Interconnect 的 M1。

建议参数：

| 参数            | 配置               |
| ------------- | ---------------- |
| Protocol      | AXI4             |
| Address Width | 40bit            |
| Data Width    | 128bit           |
| ID Width      | 8bit             |
| Read          | Supported        |
| Write         | Supported        |
| Burst         | 由 DMA IP Spec 定义 |
| Outstanding   | 由 DMA IP Spec 定义 |

## 5.3 DMA 地址访问权限

| 地址区域           | DMA Read | DMA Write | 说明               |
| -------------- | -------- | --------- | ---------------- |
| Boot ROM       | 条件允许     | No        | ROM 写入禁止         |
| System SRAM    | Yes      | Yes       | V1.0 主要 DMA 访问区域 |
| APB Peripheral | No       | No        | 默认禁止访问 MMIO      |
| DDR Reserved   | No       | No        | V1.0 不支持         |

DMA 地址必须通过 AXI Interconnect 统一译码。

不允许 DMA 绕过 Interconnect 直接连接 SRAM。

## 5.4 DMA 与 CPU Cache 一致性

DMA 与 C910MP 的 Cache 一致性必须由软件和系统访问策略保证。

V1.0 不假设 DMA AXI Master 自动具备硬件 Cache Coherency 能力。

建议采用以下策略：

* DMA Buffer 优先配置为 Non-cacheable。

* 如果 Buffer 使用 Cacheable 属性，CPU 必须执行必要的 Cache Maintenance。

* DMA 读取 CPU 写入的数据前，必须确保相关 Cache 数据已经写回。

* DMA 写入完成后，CPU 读取数据前必须执行必要的 Cache Invalidate。

最终策略需要结合 C910MP 实际 Cache Maintenance 机制确认。

***

# 6. Clock Subsystem

## 6.1 时钟架构

V1.0 采用：

**单 SoC 时钟域 + 独立 JTAG 时钟。**

所有主要 SoC 功能模块统一使用 `soc_clk`。

JTAG 使用独立的 `jtag_tck`。

V1.0 不在 CPU、AXI、DMA、SRAM 和 APB 之间引入异步时钟域转换。

## 6.2 时钟分配表

| 模块                | 时钟        | 时钟域       | 备注                |
| ----------------- | --------- | --------- | ----------------- |
| C910MP            | soc\_clk  | SOC\_CLK  | 以 C910 RTL 时钟要求为准 |
| AXI Interconnect  | soc\_clk  | SOC\_CLK  | 与 CPU 同步          |
| DMA               | soc\_clk  | SOC\_CLK  | 与 AXI 同步          |
| Boot ROM          | soc\_clk  | SOC\_CLK  | 同步访问              |
| System SRAM       | soc\_clk  | SOC\_CLK  | 同步访问              |
| AXI-to-APB Bridge | soc\_clk  | SOC\_CLK  | 同步转换              |
| UART              | soc\_clk  | SOC\_CLK  | V1.0 同步           |
| GPIO              | soc\_clk  | SOC\_CLK  | V1.0 同步           |
| Timer             | soc\_clk  | SOC\_CLK  | V1.0 同步           |
| Watchdog          | soc\_clk  | SOC\_CLK  | V1.0 同步           |
| DMA\_REG          | soc\_clk  | SOC\_CLK  | V1.0 同步           |
| SYS\_CTRL         | soc\_clk  | SOC\_CLK  | V1.0 同步           |
| PLIC              | soc\_clk  | SOC\_CLK  | C910 内部时钟要求待确认    |
| CLINT             | soc\_clk  | SOC\_CLK  | C910 内部时钟要求待确认    |
| JTAG Debug        | jtag\_tck | JTAG\_CLK | 独立时钟              |

## 6.3 时钟约束

1. `soc_clk` 是 V1.0 主要功能时钟。

2. 所有自研 AXI、APB 和 DMA 模块统一使用 `soc_clk`。

3. APB 不单独引入异步时钟域。

4. 不允许使用普通组合逻辑生成时钟。

5. 不允许通过组合逻辑直接门控时钟。

6. 如果需要降低模块活动率，应优先使用同步 Clock Enable。

7. JTAG 时钟独立处理。

8. JTAG 与 SoC 主时钟之间的跨时钟域处理必须遵循 C910 Debug 接口要求。

## 6.4 时钟频率

V1.0 暂不固定最终工作频率。

| 时钟        | 频率  | 状态                        |
| --------- | --- | ------------------------- |
| soc\_clk  | TBD | 需要结合 C910 RTL 和 FPGA 平台确定 |
| jtag\_tck | TBD | 由 Debug/JTAG 配置确定         |

仿真阶段可以使用固定周期时钟。

最终频率应结合 C910 时序要求、FPGA 资源和系统运行目标确定。

***

# 7. Reset Subsystem

## 7.1 复位架构

系统复位由 Reset Control 统一管理。

复位对象包括：

* C910MP。

* AXI Interconnect。

* Boot ROM 接口逻辑。

* System SRAM Controller。

* DMA。

* AXI-to-APB Bridge。

* UART。

* GPIO。

* Timer。

* Watchdog。

* DMA\_REG。

* SYS\_CTRL。

C910MP 内部各 Core、Cache、PLIC、CLINT 和 Debug 相关复位必须依据官方 RTL 分别确认。

## 7.2 复位连接关系

```
              External Reset
                    |
                    |
               Reset Control
                    |
          +---------+---------+
          |                   |
       SOC Reset           JTAG Reset
          |
    +-----+--------------------------+
    |         |          |           |
  C910MP   AXI Bus      DMA       Peripherals
    |         |          |           |
  Core0    Decoder    DMA_CTRL      UART
  Core1    Router     DMA_AXI       GPIO
  Cache    Arbiter                  Timer
  PLIC     Default                  WDT
  CLINT                              SYS_CTRL
```

以上为逻辑复位关系图，不代表 C910MP 的实际复位端口已经确定。

## 7.3 复位要求

1. 系统复位期间，各模块必须进入确定状态。

2. AXI 接口在复位期间不得产生有效事务。

3. DMA 在复位后不得继续执行旧事务。

4. APB 外设复位后，寄存器恢复到规定复位值。

5. Interconnect 内部事务状态必须清除。

6. Outstanding Transaction 状态必须清除。

7. CPU Reset Vector 必须与 Boot ROM 启动地址匹配。

8. Core 1 的复位和启动方式必须遵循 C910 集成要求。

9. 不得在未确认 C910 复位时序的情况下直接连接复位信号。

## 7.4 复位释放策略

V1.0 统一 SoC 功能时钟域采用同步释放策略。

设计建议：

* 复位请求有效时，使模块进入复位状态。

* 复位释放时，保证 `soc_clk` 已经稳定。

* 复位释放经过同步处理后再允许功能模块正常工作。

* 不同异步时钟域的复位释放必须分别同步。

对于 C910MP：

复位的有效极性、异步/同步要求、复位顺序和各复位端口的关系，必须以官方 RTL 和集成资料为准。

## 7.5 Core 1 启动约束

V1.0 采用分阶段双核启动：

第一阶段：

* Core 0 正常启动。

* Core 1 保持受控状态。

* 完成 Core 0 的 Boot ROM 启动及基础外设验证。

第二阶段：

* 根据 C910 支持的启动机制配置 Core 1。

* 释放 Core 1。

* 验证双核 SRAM 访问。

* 验证核间软件中断。

Core 1 的启动控制不允许直接假设通过 SYS\_CTRL 某个自定义寄存器即可完成。

实际启动控制方式为 TBD。

***

# 8. Interrupt Subsystem

## 8.1 中断架构

V1.0 使用 C910MP 内部 PLIC 和 CLINT。

不额外实例化外部 PLIC 或 CLINT。

中断分为：

1. C910MP 内部软件中断。

2. C910MP 内部定时器中断。

3. SoC 外设产生的外部中断。

## 8.2 外部中断连接

外设中断连接关系：

```
       UART IRQ
          |
       GPIO IRQ
          |
       Timer IRQ
          |
        WDT IRQ
          |
       DMA IRQ
          |
          v
    C910MP External
    Interrupt Inputs
          |
          v
       Internal PLIC
          |
          v
       Core 0 / Core 1
```

## 8.3 中断源规划

| 中断源       | 产生模块      | 目标          | 中断编号 |
| --------- | --------- | ----------- | ---- |
| UART IRQ  | UART      | C910MP PLIC | TBD  |
| GPIO IRQ  | GPIO      | C910MP PLIC | TBD  |
| Timer IRQ | APB Timer | C910MP PLIC | TBD  |
| WDT IRQ   | Watchdog  | C910MP PLIC | TBD  |
| DMA IRQ   | DMA       | C910MP PLIC | TBD  |

具体中断编号需要在中断映射表中统一分配。

C910MP 外部中断输入基线为 144 路，但实际端口及可用输入数量必须以官方 RTL 为准。

## 8.4 CLINT 中断

CLINT 使用 C910MP 内部实现。

主要中断：

| 中断类型                          | 来源                       |
| ----------------------------- | ------------------------ |
| Machine Software Interrupt    | CLINT                    |
| Supervisor Software Interrupt | CLINT                    |
| Timer Interrupt               | CLINT / C910 内部 Timer 机制 |

需要支持：

* Core 0 Software Interrupt。

* Core 1 Software Interrupt。

* Core 0 Timer Interrupt。

* Core 1 Timer Interrupt。

* 中断清除。

* 双核中断响应。

具体端口和寄存器映射以 C910MP 集成资料为准。

## 8.5 中断信号约束

外设中断必须满足：

1. 中断产生条件明确。

2. 中断清除条件明确。

3. 中断信号电平或脉冲属性明确。

4. 中断信号保持时间满足 PLIC 接收要求。

5. 多路中断同时发生时，不允许相互覆盖。

6. 中断清除后不得持续产生无效中断。

7. 中断复位行为必须明确。

每个外设的中断时序在对应 IP Spec 和 Interface Spec 中进一步定义。

***

# 9. Address Map 集成约束

## 9.1 SoC 地址空间

| Module         | Base Address | End Address  | Size   | Status        |
| -------------- | ------------ | ------------ | ------ | ------------- |
| Boot ROM       | 0x0000\_0000 | 0x0000\_FFFF | 64 KB  | Supported     |
| System SRAM    | 0x1000\_0000 | 0x1003\_FFFF | 256 KB | Supported     |
| APB Peripheral | 0x4000\_0000 | 0x400F\_FFFF | 1 MB   | Supported     |
| UART           | 0x4000\_0000 | 0x4000\_0FFF | 4 KB   | Draft         |
| GPIO           | 0x4000\_1000 | 0x4000\_1FFF | 4 KB   | Draft         |
| Timer          | 0x4000\_2000 | 0x4000\_2FFF | 4 KB   | Draft         |
| Watchdog       | 0x4000\_3000 | 0x4000\_3FFF | 4 KB   | Draft         |
| DMA\_REG       | 0x4000\_4000 | 0x4000\_4FFF | 4 KB   | Draft         |
| SYS\_CTRL      | 0x4000\_5000 | 0x4000\_5FFF | 4 KB   | Draft         |
| DDR Reserved   | 0x8000\_0000 | 0xBFFF\_FFFF | 1 GB   | V2.0 Reserved |

说明：

1. APB Peripheral 为父级地址窗口。

2. UART 至 SYS\_CTRL 为 APB 子地址窗口。

3. 父级窗口和子级窗口属于包含关系，不是地址冲突。

4. C910MP 内部 PLIC / CLINT 地址窗口需要单独核对。

5. 所有地址窗口必须避免实际译码冲突。

## 9.2 地址映射冲突检查

原 Architecture Spec 第 12 节存在一份与第 8.5 节不同的 APB 地址表。

本 Integration Spec 暂时以 Architecture Spec 第 8.5 节为基线。

在地址映射最终定版前，需要完成：

* C910MP 内部地址映射检查。

* PLIC / CLINT 地址窗口检查。

* CPU 可访问地址空间检查。

* APB 子地址窗口检查。

* DMA 可访问地址空间检查。

如果后续发现冲突，必须通过架构变更流程修改，不得在 RTL 中静默调整地址。

***

# 10. SYS\_CTRL 集成约束

SYS\_CTRL 通过 APB 总线接入系统。

主要负责系统配置和状态管理。

建议集成内容：

| 功能                     | 说明                       |
| ---------------------- | ------------------------ |
| Chip ID                | SoC 标识                   |
| SoC Version            | 版本信息                     |
| System Status          | 系统状态                     |
| Reset Status           | 复位状态                     |
| Clock Status           | 时钟状态                     |
| Core 1 Startup Control | Core 1 启动控制，依赖 C910 实际机制 |
| DMA Status             | DMA 状态                   |
| Software Reset         | 软件复位请求，是否实现待定            |

SYS\_CTRL 不应直接替代 Reset Control 或 Clock Control。

SYS\_CTRL 负责寄存器配置和状态读取，真正的复位及相关时钟控制由对应系统控制逻辑执行。

***

# 11. Debug / JTAG 集成

V1.0 保留 C910MP Debug / JTAG 集成能力。

主要要求：

1. 保留 C910MP 所需的 JTAG 信号连接。

2. JTAG 使用独立 `jtag_tck`。

3. Debug 接口与 SoC 主时钟之间的 CDC 按 C910 实际实现处理。

4. 不得随意将 Debug 信号 Tie-off。

5. 不得删除 C910 启动和调试所需的 Debug 逻辑。

6. Debug ROM、Debug Module 和相关访问路径以 OpenC910 RTL 为准。

具体 JTAG 端口、复位关系和 Tie-off 要求为 TBD。

***

# 12. SoC 顶层集成约束

## 12.1 顶层职责

SoC Top 负责：

1. 实例化各 IP。

2. 连接 AXI 总线。

3. 连接 APB 总线。

4. 分配系统时钟。

5. 分配系统复位。

6. 汇总外设中断。

7. 连接 C910MP。

8. 连接 Debug / JTAG。

9. 连接系统外部接口。

SoC Top 不应承载复杂的 AXI 仲裁、DMA 控制或 APB 外设内部逻辑。

这些功能必须由独立 IP 实现。

## 12.2 第三方 IP 集成要求

C910MP 属于第三方 IP。

必须遵循：

* 保留官方 RTL。

* 不直接修改 C910 内部实现。

* 通过 Wrapper 完成必要的系统适配。

* 对未使用端口按照官方集成要求处理。

* 对必要的 Tie-off 信号逐项确认。

* 保留官方 IP 版本信息。

* 记录所有集成配置。

C910 Wrapper 负责连接和适配，不应重新实现 C910 内部功能。

## 12.3 自研 IP 集成要求

自研 IP 统一遵守：

* RTL 使用 Verilog-2001。

* 接口定义遵循 Interface Spec。

* 参数定义遵循 RTL Coding Specification。

* 复位行为必须明确。

* 时钟域必须明确。

* 中断行为必须明确。

* 地址空间必须明确。

* 不允许存在未定义的非法访问行为。

***

# 13. SoC 集成待确认事项

以下项目必须在取得 C910MP 实际 RTL 或其他必要资料后确认。

| 编号          | 待确认事项                    | 影响范围             | 确认依据       |
| ----------- | ------------------------ | ---------------- | ---------- |
| INT-TBD-001 | C910MP 顶层模块名称及端口         | C910 Wrapper     | 官方 RTL     |
| INT-TBD-002 | C910 AXI Master 实际端口数量   | AXI Interconnect | 官方 RTL     |
| INT-TBD-003 | C910 AXI 地址/数据/ID 位宽     | AXI Interconnect | 官方 RTL     |
| INT-TBD-004 | ARLEN / AWLEN 实际位宽       | AXI Interconnect | 官方 RTL     |
| INT-TBD-005 | C910 AXI 是否需要额外协议适配      | AXI Wrapper      | 官方 RTL     |
| INT-TBD-006 | C910 Clock 端口及要求         | Clock Control    | 官方 RTL     |
| INT-TBD-007 | C910 Reset 端口及有效极性       | Reset Control    | 官方 RTL     |
| INT-TBD-008 | C910 复位释放时序              | Reset Control    | 集成资料       |
| INT-TBD-009 | Core 1 启动机制              | CPU Subsystem    | 官方 RTL     |
| INT-TBD-010 | PLIC 外部中断端口定义            | Interrupt        | 官方 RTL     |
| INT-TBD-011 | PLIC 实际可用中断输入数量          | Interrupt        | 官方 RTL     |
| INT-TBD-012 | PLIC 中断输入映射              | Interrupt        | RTL / 用户手册 |
| INT-TBD-013 | CLINT Timer 输入连接         | Interrupt        | 官方 RTL     |
| INT-TBD-014 | C910 内部地址映射              | Address Map      | 用户手册 / RTL |
| INT-TBD-015 | C910 Debug / JTAG 端口     | Debug            | 官方 RTL     |
| INT-TBD-016 | C910 Power / DFT Tie-off | CPU Wrapper      | 官方 RTL     |
| INT-TBD-017 | DMA Cache 一致性最终策略        | DMA / Software   | Cache 文档   |
| INT-TBD-018 | APB MMIO 与 C910 地址映射是否冲突 | Address Map      | 用户手册 / RTL |

在这些问题确认之前，不应将相关接口和参数标记为 Final。

***

# 14. SoC 集成验证要求

## 14.1 CPU 集成验证

| 编号         | 验证项目               | 验证目标                    |
| ---------- | ------------------ | ----------------------- |
| INT-TC-001 | CPU Reset          | 验证 CPU 复位行为             |
| INT-TC-002 | Core 0 Boot        | 验证 Core 0 从 Boot ROM 启动 |
| INT-TC-003 | Core 0 SRAM Access | 验证 CPU 访问 SRAM          |
| INT-TC-004 | Core 0 APB Access  | 验证 CPU 访问 APB 外设        |
| INT-TC-005 | Core 1 Startup     | 验证 Core 1 启动            |
| INT-TC-006 | Dual Core Access   | 验证双核共享资源访问              |

## 14.2 AXI 集成验证

| 编号         | 验证项目                     | 验证目标          |
| ---------- | ------------------------ | ------------- |
| INT-TC-010 | CPU Read                 | CPU 读事务正确     |
| INT-TC-011 | CPU Write                | CPU 写事务正确     |
| INT-TC-012 | DMA Read                 | DMA 读事务正确     |
| INT-TC-013 | DMA Write                | DMA 写事务正确     |
| INT-TC-014 | Multi-Master Arbitration | 多 Master 仲裁正确 |
| INT-TC-015 | Read / Write Concurrent  | 读写并发正确        |
| INT-TC-016 | Outstanding Transaction  | 多笔事务管理正确      |
| INT-TC-017 | Response Routing         | 响应返回正确 Master |
| INT-TC-018 | Invalid Address          | 非法地址响应正确      |
| INT-TC-019 | Backpressure             | 背压处理正确        |

## 14.3 APB 集成验证

| 编号         | 验证项目             | 验证目标           |
| ---------- | ---------------- | -------------- |
| INT-TC-020 | UART Access      | UART 读写正确      |
| INT-TC-021 | GPIO Access      | GPIO 读写正确      |
| INT-TC-022 | Timer Access     | Timer 读写正确     |
| INT-TC-023 | Watchdog Access  | WDT 读写正确       |
| INT-TC-024 | DMA\_REG Access  | DMA 寄存器访问正确    |
| INT-TC-025 | SYS\_CTRL Access | SYS\_CTRL 访问正确 |
| INT-TC-026 | APB Wait State   | APB 等待状态处理正确   |
| INT-TC-027 | APB Error        | APB 错误响应转换正确   |

## 14.4 DMA 集成验证

| 编号         | 验证项目                 | 验证目标            |
| ---------- | -------------------- | --------------- |
| INT-TC-030 | DMA Basic Transfer   | 基本数据搬运          |
| INT-TC-031 | DMA Different Length | 不同长度搬运          |
| INT-TC-032 | DMA Address Boundary | 地址边界处理          |
| INT-TC-033 | DMA AXI Error        | AXI 错误处理        |
| INT-TC-034 | DMA Interrupt        | DMA 中断产生        |
| INT-TC-035 | DMA Reset            | DMA 复位行为        |
| INT-TC-036 | CPU / DMA Concurrent | CPU 和 DMA 并发访问  |
| INT-TC-037 | Cache Consistency    | CPU 与 DMA 数据一致性 |

## 14.5 Clock / Reset 集成验证

| 编号         | 验证项目             | 验证目标        |
| ---------- | ---------------- | ----------- |
| INT-TC-040 | Power-on Reset   | 上电复位        |
| INT-TC-041 | Reset Release    | 复位释放行为      |
| INT-TC-042 | Reset During AXI | AXI 事务期间复位  |
| INT-TC-043 | Reset During DMA | DMA 搬运期间复位  |
| INT-TC-044 | APB Reset        | APB 外设复位    |
| INT-TC-045 | Clock Enable     | 时钟使能行为      |
| INT-TC-046 | JTAG Clock       | JTAG 独立时钟行为 |

## 14.6 Interrupt 集成验证

| 编号         | 验证项目                  | 验证目标                |
| ---------- | --------------------- | ------------------- |
| INT-TC-050 | UART IRQ              | UART 中断             |
| INT-TC-051 | GPIO IRQ              | GPIO 中断             |
| INT-TC-052 | Timer IRQ             | Timer 中断            |
| INT-TC-053 | WDT IRQ               | Watchdog 中断         |
| INT-TC-054 | DMA IRQ               | DMA 中断              |
| INT-TC-055 | Multiple IRQ          | 多路中断                |
| INT-TC-056 | PLIC Priority         | PLIC 优先级            |
| INT-TC-057 | PLIC Claim / Complete | 中断 Claim / Complete |
| INT-TC-058 | CLINT Software IRQ    | 软件中断                |
| INT-TC-059 | CLINT Timer IRQ       | 定时器中断               |
| INT-TC-060 | Dual Core Interrupt   | 双核中断                |

***

# 15. 集成实施顺序

建议按照以下顺序完成 SoC 集成。

| 阶段       | 集成内容                      | 完成目标                   |
| -------- | ------------------------- | ---------------------- |
| Stage 0  | 获取并运行 OpenC910            | 确认 CPU 独立运行            |
| Stage 1  | C910 Wrapper              | 完成 CPU 端口和参数确认         |
| Stage 2  | Clock / Reset             | 完成基础时钟复位连接             |
| Stage 3  | Boot ROM / SRAM           | CPU 能够访问存储器            |
| Stage 4  | AXI Interconnect          | CPU 能够访问多个 AXI Slave   |
| Stage 5  | AXI-to-APB                | 完成 MMIO 访问             |
| Stage 6  | UART / GPIO / Timer / WDT | 完成基础外设                 |
| Stage 7  | SYS\_CTRL                 | 完成系统控制                 |
| Stage 8  | DMA                       | 完成 Memory-to-Memory 搬运 |
| Stage 9  | PLIC / CLINT              | 完成中断连接                 |
| Stage 10 | Core 1                    | 完成双核启动                 |
| Stage 11 | SoC UVM                   | 完成系统级验证                |

注意：

在 C910MP 实际 AXI 接口、时钟和复位要求尚未确认之前，不建议直接开发完整 SoC Top 并假设接口连接正确。

***

# 16. V1.0 集成验收标准

V1.0 集成完成需要满足以下要求。

## 16.1 CPU

* C910MP 正确完成复位。

* Core 0 从 Boot ROM 正常启动。

* CPU 能够访问 System SRAM。

* CPU 能够访问 APB 外设。

* UART 能够输出启动信息。

* Core 1 按照确定的策略启动或保持受控状态。

## 16.2 AXI

* C910MP 能够访问所有合法 AXI Slave。

* DMA 能够访问允许的存储区域。

* AXI Read / Write 正常。

* 多 Master 仲裁正确。

* AXI 响应路由正确。

* 非法地址能够返回错误响应。

* Backpressure 不会造成事务丢失。

## 16.3 APB

* CPU 能够访问所有 APB 外设。

* AXI-to-APB 转换正确。

* APB Wait State 处理正确。

* APB Error 能够正确返回 AXI。

* 地址译码无冲突。

## 16.4 DMA

* DMA 能够完成 Memory-to-Memory 数据搬运。

* DMA 完成状态正确。

* DMA 错误状态正确。

* DMA 中断正常。

* CPU / DMA 数据一致性策略得到验证。

## 16.5 Interrupt

* 外设中断能够进入 C910MP PLIC。

* CLINT 软件中断正常。

* CLINT 定时器中断正常。

* 多路中断能够正确处理。

## 16.6 Clock / Reset

* SoC 主功能模块工作在 `soc_clk` 时钟域。

* JTAG 使用独立 `jtag_tck`。

* 复位释放满足各 IP 要求。

* 复位期间不存在非法 AXI / APB 事务。

* 各模块复位后状态确定。

***

# 17. 文档维护

本文档是 SoC 集成基线。

出现以下情况时必须更新：

1. CPU IP 版本发生变化。

2. AXI Master / Slave 数量发生变化。

3. AXI 参数发生变化。

4. APB 外设发生变化。

5. 地址空间发生变化。

6. 时钟架构发生变化。

7. 复位架构发生变化。

8. 中断源或中断映射发生变化。

9. DMA 访问策略发生变化。

10. DDR Subsystem 开始集成。

所有集成变更必须记录：

* 变更原因。

* 影响 IP。

* 影响接口。

* 影响地址空间。

* 影响验证用例。

* 变更版本。

***

# 18. 当前集成基线总结

V1.0 SoC 集成架构：

**C910MP Dual Core + AXI Interconnect + Boot ROM + System SRAM + DMA + AXI-to-APB + APB Peripherals。**

时钟架构：

**单 SoC 时钟域&#x20;**`soc_clk`**&#x20;+ 独立 JTAG 时钟&#x20;**`jtag_tck`**。**

中断架构：

**C910MP 内部 PLIC / CLINT，不额外实例化外部控制器。**

存储架构：

**Boot ROM + System SRAM，V1.0 不集成 DDR。**

DMA 架构：

**DMA 通过独立 AXI Master 访问系统存储器，DMA 控制寄存器通过 APB 访问。**

第三方 IP 集成策略：

**保留 OpenC910 原始 RTL，通过 Wrapper 完成 SoC 集成，不直接修改 C910 内部实现。**

本文档中所有标记为 TBD 的项目，必须在对应官方 RTL、用户手册或集成资料确认后才能转为 Final。
