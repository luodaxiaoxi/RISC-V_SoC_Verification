# Interface Specification

## 1. Document Information

| Item             | Description               |
| ---------------- | ------------------------- |
| Interface Name   | \[接口名称]                   |
| Interface ID     | \[唯一编号，例如 IF-AXI-001]     |
| Master IP        | \[Master模块]               |
| Slave IP         | \[Slave模块]                |
| Protocol         | AXI / AHB / APB / Custom  |
| Protocol Version | \[协议版本]                   |
| Document Version | \[版本号]                    |
| Status           | Draft / Review / Approved |

### 1.1 Revision History

| Version | Date | Author | Description     |
| ------- | ---- | ------ | --------------- |
| V0.1    |      |        | Initial version |

### 1.2 Reference Documents

| Document                       | Description |
| ------------------------------ | ----------- |
| IP Specification               | IP功能规格      |
| Protocol Specification         | 总线协议        |
| SoC Architecture Specification | SoC架构       |

***

## 2. Interface Overview

### 2.1 Interface Description

描述接口的用途及其在系统中的作用。

### 2.2 Interface Connection

| Interface | Source    | Destination |
| --------- | --------- | ----------- |
| IF-001    | Master IP | Slave IP    |

### 2.3 Interface Block Diagram

在此插入接口连接框图。

### 2.4 Protocol Configuration

| Item                | Value         |
| ------------------- | ------------- |
| Protocol            | AXI4          |
| Data Width          | 32 / 64 / 128 |
| Address Width       |               |
| ID Width            |               |
| Burst Support       | Yes / No      |
| Outstanding Support | Yes / No      |
| Exclusive Access    | Yes / No      |
| Atomic Operation    | Yes / No      |
| Clock Domain        |               |
| Reset Domain        |               |

不支持的协议特性必须明确标记，不可留给 RTL 实现者自行判断。

***

## 3. Signal Definition

### 3.1 Signal List

| Signal Name | Direction | Width | Description   | Active Level |
| ----------- | --------- | ----- | ------------- | ------------ |
| aclk        | Input     | 1     | Clock         | Rising Edge  |
| aresetn     | Input     | 1     | Reset         | Low          |
| awvalid     | Input     | 1     | Address Valid | High         |
| awready     | Output    | 1     | Address Ready | High         |

### 3.2 Signal Group

按照协议通道划分信号。

例如 AXI4：

* Global Signals

* Write Address Channel

* Write Data Channel

* Write Response Channel

* Read Address Channel

* Read Data Channel

### 3.3 Signal Relationship

描述信号之间的依赖关系。

***

## 4. Clock Specification

### 4.1 Clock Source

### 4.2 Clock Frequency

### 4.3 Clock Edge

### 4.4 Clock Domain Relationship

描述接口是否存在异步时钟关系。

### 4.5 Clock Switching / Gating

描述时钟切换或门控期间的接口行为。

***

## 5. Reset Specification

### 5.1 Reset Signal

### 5.2 Reset Polarity

### 5.3 Reset Assertion

### 5.4 Reset Deassertion

### 5.5 Reset During Transaction

明确接口在事务执行期间发生复位时的行为。

| Scenario                    | Expected Behavior |
| --------------------------- | ----------------- |
| Reset during idle           |                   |
| Reset during address phase  |                   |
| Reset during data phase     |                   |
| Reset during response phase |                   |
| Reset release               |                   |

***

## 6. Protocol Behavior

### 6.1 Basic Handshake

描述 VALID/READY 或其他握手机制。

### 6.2 Transaction Flow

描述一个完整事务从请求到响应的过程。

### 6.3 Timing Diagram

在此插入正常事务时序图。

### 6.4 Backpressure

描述接收端无法接收数据时的行为。

### 6.5 Transaction Ordering

描述事务顺序约束。

### 6.6 Outstanding Transaction

描述允许同时存在的未完成事务数量。

### 6.7 Response Behavior

描述响应时机、响应顺序及响应状态。

### 6.8 Error Response

描述错误响应和错误传播机制。

### 6.9 Illegal Transaction

描述非法事务的处理方式。

***

## 7. Protocol-Specific Definition

根据接口类型填写对应章节。

### 7.1 AXI Interface

#### Address Channel

* Address Width:

* ID Width:

* Burst Type:

* Burst Length:

* Burst Size:

* Alignment:

* Outstanding Limit:

#### Write Data Channel

* Data Width:

* Byte Strobe:

* Data Ordering:

* Last Beat:

* Write Data Interleaving:

#### Write Response Channel

* Response Type:

* Response Ordering:

* ID Matching:

#### Read Data Channel

* Data Width:

* Last Beat:

* Response Type:

* ID Matching:

#### Additional Constraints

描述协议版本、可选特性和 IP 自身限制。

### 7.2 AHB Interface

* HADDR:

* HTRANS:

* HWRITE:

* HSIZE:

* HBURST:

* HREADY:

* HRESP:

* HSEL:

描述 Address Phase、Data Phase、Wait State、Error Response 等行为。

### 7.3 APB Interface

* PADDR:

* PSEL:

* PENABLE:

* PWRITE:

* PWDATA:

* PRDATA:

* PREADY:

* PSLVERR:

描述 Setup Phase、Access Phase、Wait State、Error Response 等行为。

***

## 8. Timing Constraints

| Timing Item        | Requirement | Description |
| ------------------ | ----------- | ----------- |
| Setup Time         |             |             |
| Hold Time          |             |             |
| Response Latency   |             |             |
| Maximum Wait Cycle |             |             |

如果协议本身不定义某项指标，应明确说明由系统集成约束或实现时序决定。

***

## 9. CDC and RDC Requirements

### 9.1 Clock Domain Crossing

描述跨时钟域信号和数据通路。

### 9.2 Synchronization Method

描述同步器、握手或异步 FIFO 等实现方式。

### 9.3 Reset Domain Crossing

描述不同复位域之间的交互。

### 9.4 CDC/RDC Constraints

列出需要配置的 CDC/RDC 工具约束。

### 9.5 CDC/RDC Verification Points

***

## 10. Interface Verification Requirements

| Interface Requirement ID | Verification Item        | Expected Result |
| ------------------------ | ------------------------ | --------------- |
| IF-001                   | Basic Handshake          |                 |
| IF-002                   | Backpressure             |                 |
| IF-003                   | Reset During Transaction |                 |
| IF-004                   | Error Response           |                 |
| IF-005                   | Outstanding Transaction  |                 |

***

## 11. Protocol Assertions

列出需要实现的协议断言。

| Assertion ID | Check Item        | Description |
| ------------ | ----------------- | ----------- |
| SVA-001      | VALID Stability   |             |
| SVA-002      | Response Validity |             |
| SVA-003      | Reset Behavior    |             |

断言必须以协议版本和接口约束为依据，避免将非强制规则误写成协议断言。

***

## 12. Interface Review Checklist

* 接口连接关系明确

* 协议版本明确

* 所有信号定义完整

* 信号方向和位宽正确

* Clock/Reset 关系明确

* 握手行为明确

* Backpressure 行为明确

* Outstanding 和 Ordering 约束明确

* Error Response 行为明确

* Reset During Transaction 行为明确

* CDC/RDC 要求明确

* 接口验证点完整

* 协议断言已规划

* 文档已完成评审
