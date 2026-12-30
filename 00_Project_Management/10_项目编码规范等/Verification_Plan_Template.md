# Verification Plan

## 1. Document Information

| Item                 | Description               |
| -------------------- | ------------------------- |
| IP Name              | \[IP名称]                   |
| IP ID                | \[IP编号]                   |
| Verification Plan ID | \[例如 VP-AXI-001]          |
| Verification Version | \[版本号]                    |
| RTL Version          | \[RTL版本]                  |
| Verification Owner   | \[验证负责人]                  |
| Reviewer             | \[评审人]                    |
| Status               | Draft / Review / Approved |

### 1.1 Revision History

| Version | Date | Author | Description     |
| ------- | ---- | ------ | --------------- |
| V0.1    |      |        | Initial version |

### 1.2 Reference Documents

| Document                | Version |
| ----------------------- | ------- |
| IP Specification        |         |
| Interface Specification |         |
| Register Specification  |         |
| Protocol Specification  |         |

***

## 2. Verification Objective

### 2.1 Verification Scope

明确本次验证覆盖的功能范围。

### 2.2 Out of Scope

明确本次验证不负责的内容。

### 2.3 Verification Goals

* 功能行为符合 IP Specification。

* 接口行为符合 Interface Specification。

* 协议行为符合对应协议标准及接口约束。

* 异常处理行为符合规格。

* 关键功能覆盖率达到项目目标。

* 无未解决的高严重度 Bug。

***

## 3. DUT Information

### 3.1 DUT Overview

描述 DUT 的功能和内部结构。

### 3.2 DUT Configuration

| Parameter   | Value |
| ----------- | ----- |
| DATA\_WIDTH |       |
| ADDR\_WIDTH |       |
| ID\_WIDTH   |       |
| FIFO\_DEPTH |       |

### 3.3 DUT Interface

| Interface  | Protocol | Agent Type |
| ---------- | -------- | ---------- |
| AXI Master | AXI4     | Active     |
| AXI Slave  | AXI4     | Active     |
| APB        | APB      | Active     |

### 3.4 Clock and Reset

描述 DUT 的时钟、复位及相关配置。

***

## 4. Verification Strategy

### 4.1 Verification Methodology

说明使用的验证方法。

* UVM-based constrained random verification

* Directed Test

* Assertion-based Verification

* Register Model Verification

* Formal Verification

* Coverage-driven Verification

* System-level Verification

根据 IP 的复杂程度选择，不要求每个 IP 都使用全部方法。

### 4.2 Verification Environment Architecture

插入 UVM 验证环境结构图。

### 4.3 UVM Component Description

| Component          | Responsibility |
| ------------------ | -------------- |
| Agent              | 接口驱动与采样        |
| Driver             | 驱动 DUT 接口      |
| Monitor            | 独立采样 DUT 实际信号  |
| Sequencer          | 管理激励事务         |
| Scoreboard         | 检查 DUT 输出      |
| Reference Model    | 独立计算预期结果       |
| Coverage Collector | 收集功能覆盖率        |
| Virtual Sequencer  | 管理多 Agent 协同   |
| Virtual Sequence   | 组织系统级场景        |

### 4.4 Verification Architecture

说明各 Agent、Monitor、Scoreboard、Reference Model 之间的连接关系。

### 4.5 Reference Model Strategy

描述参考模型如何独立于 DUT RTL 计算预期结果。

### 4.6 Scoreboard Strategy

描述数据比较、事务匹配、ID 管理、乱序响应和异常处理策略。

***

## 5. Verification Feature List

列出需要验证的所有功能特性。

| Feature ID | Feature            | Description | Priority |
| ---------- | ------------------ | ----------- | -------- |
| FEAT-001   | Basic Function     |             | High     |
| FEAT-002   | Boundary Condition |             | High     |
| FEAT-003   | Error Handling     |             | High     |
| FEAT-004   | Reset              |             | Medium   |

***

## 6. Verification Test Plan

这是核心章节。

每个 Test Case 必须关联对应 Requirement ID。

| Test ID | Requirement ID | Test Scenario  | Test Method     | Expected Result | Priority |
| ------- | -------------- | -------------- | --------------- | --------------- | -------- |
| TC-001  | IP-001         | Basic Function | Directed        |                 | High     |
| TC-002  | IP-002         | Boundary Test  | Random          |                 | High     |
| TC-003  | IP-003         | Error Test     | Directed        |                 | High     |
| TC-004  | IF-001         | Protocol Test  | Assertion       |                 | High     |
| TC-005  | RST-001        | Reset Test     | Directed/Random |                 | High     |

### 6.1 Basic Function Test

验证正常工作流程。

### 6.2 Boundary Test

验证边界条件，例如：

* 最小数据长度

* 最大数据长度

* 最小地址

* 最大地址

* FIFO Empty

* FIFO Full

* 最大 Outstanding

### 6.3 Random Test

描述随机激励策略、约束条件和随机测试目标。

### 6.4 Error Test

验证非法访问、错误响应、超时和异常输入。

### 6.5 Reset Test

验证不同工作状态下的复位行为。

### 6.6 Stress Test

验证高负载、并发、持续运行和资源竞争场景。

### 6.7 Power Management Test

如果 DUT 支持低功耗，则验证 Power Down、Wakeup、Retention 和 Isolation。

***

## 7. Protocol Verification

如果 IP 包含总线接口，则填写本章节。

| Protocol Check ID | Verification Item        | Method          |
| ----------------- | ------------------------ | --------------- |
| PRO-001           | VALID/READY Handshake    | SVA             |
| PRO-002           | Backpressure             | Directed/Random |
| PRO-003           | Transaction Ordering     | Scoreboard      |
| PRO-004           | Outstanding Transaction  | Random          |
| PRO-005           | Error Response           | Directed        |
| PRO-006           | Reset During Transaction | Directed/Random |

***

## 8. Register Verification

如果 IP 包含寄存器，则填写。

| Register Test ID | Test Item       | Method   |
| ---------------- | --------------- | -------- |
| REG-001          | Reset Value     | RAL      |
| REG-002          | RW Access       | RAL      |
| REG-003          | RO Access       | RAL      |
| REG-004          | WO Access       | RAL      |
| REG-005          | W1C Access      | RAL      |
| REG-006          | Reserved Bits   | RAL      |
| REG-007          | Illegal Address | Directed |

***

## 9. Assertion Plan

列出需要实现的 SVA 检查项。

| Assertion ID | Check Item          | Description | Priority |
| ------------ | ------------------- | ----------- | -------- |
| SVA-001      | Handshake Stability |             | High     |
| SVA-002      | Reset Behavior      |             | High     |
| SVA-003      | FIFO Overflow       |             | High     |
| SVA-004      | FIFO Underflow      |             | High     |

说明每条断言的时钟、复位禁用条件、前提假设和检查范围。

***

## 10. Functional Coverage Plan

### 10.1 Feature Coverage

| Coverpoint | Coverage Item      | Goal |
| ---------- | ------------------ | ---- |
| CP-001     | Basic Function     | 100% |
| CP-002     | Boundary Condition | 100% |
| CP-003     | Error Condition    | 100% |

### 10.2 Protocol Coverage

| Coverpoint | Coverage Item | Goal |
| ---------- | ------------- | ---- |
| CP-101     | Burst Type    |      |
| CP-102     | Burst Length  |      |
| CP-103     | Response Type |      |
| CP-104     | Backpressure  |      |

### 10.3 Cross Coverage

描述需要交叉覆盖的功能组合。

例如：

* Burst Type × Burst Length

* Master ID × Response Type

* Reset State × Outstanding Transaction

* FIFO State × Read/Write Operation

### 10.4 Coverage Exclusion

列出不适用或不可达的覆盖项，并说明理由。

***

## 11. Code Coverage Plan

| Coverage Type      | Target | Goal |
| ------------------ | ------ | ---- |
| Line Coverage      |        |      |
| Branch Coverage    |        |      |
| Condition Coverage |        |      |
| Toggle Coverage    |        |      |
| FSM Coverage       |        |      |

说明覆盖率统计范围、排除项和工具配置。

***

## 12. Formal Verification Plan

如果适用，填写。

| Formal ID | Verification Target | Property         |
| --------- | ------------------- | ---------------- |
| FV-001    | Arbitration         | Grant One-hot    |
| FV-002    | FIFO                | No Overflow      |
| FV-003    | FIFO                | No Underflow     |
| FV-004    | State Machine       | Legal Transition |

说明 Formal 的假设、约束、证明目标及未证明项的处理方式。

***

## 13. CDC/RDC Verification Plan

### 13.1 CDC Verification

* Clock Domain Inventory

* Synchronizer Check

* Multi-bit CDC

* Handshake CDC

* Asynchronous FIFO

* Reset Synchronization

### 13.2 RDC Verification

* Reset Domain Inventory

* Reset Synchronizer

* Reset Release

* Reset Reconvergence

* Reset Interaction

### 13.3 CDC/RDC Closure Criteria

明确告警分类、整改要求及 Waiver 审批要求。

***

## 14. Regression Plan

### 14.1 Test Suite

| Test Suite | Description |
| ---------- | ----------- |
| Sanity     | 基础功能测试      |
| Directed   | 定向功能测试      |
| Random     | 随机测试        |
| Stress     | 压力测试        |
| Reset      | 复位测试        |
| Error      | 异常测试        |

### 14.2 Regression Configuration

| Item                  | Configuration |
| --------------------- | ------------- |
| Simulator             |               |
| Compile Options       |               |
| Simulation Timeout    |               |
| Random Seed           |               |
| Regression Test Count |               |

### 14.3 Regression Criteria

明确 PASS/FAIL 判定、超时处理、错误日志检查和失败重跑策略。

***

## 15. Verification Completion Criteria

验证完成必须满足以下条件：

* 所有高优先级需求均有对应验证用例。

* 所有关键功能测试通过。

* 所有协议检查通过。

* 所有关键 Assertion 通过。

* 功能覆盖率达到目标。

* Code Coverage 达到项目目标或完成合理豁免。

* Formal 验证完成或未证明项已有解释。

* CDC/RDC 告警已完成分类和处理。

* Regression 无未解释失败。

* 所有高严重度 Bug 已关闭。

* 所有 Waiver 已完成评审。

* 验证报告已完成评审。

***

## 16. Requirement Traceability Matrix

建立需求到验证证据的追溯关系。

| Requirement ID | Specification Section | Test ID | Assertion ID | Coverage ID | Status |
| -------------- | --------------------- | ------- | ------------ | ----------- | ------ |
| IP-001         | 4.1                   | TC-001  | SVA-001      | CP-001      |        |
| IF-001         | 6.1                   | TC-004  | SVA-002      | CP-101      |        |
| RST-001        | 6.2                   | TC-005  | SVA-003      | CP-201      |        |

***

## 17. Bug Tracking Summary

| Bug ID  | Description | Severity | Root Cause | Status | Regression Test |
| ------- | ----------- | -------- | ---------- | ------ | --------------- |
| BUG-001 |             |          |            |        |                 |

***

## 18. Verification Risks and Open Issues

| Risk ID  | Description | Impact | Mitigation |
| -------- | ----------- | ------ | ---------- |
| RISK-001 |             |        |            |

***

## 19. Verification Review Checklist

* 所有需求均有唯一 ID

* 验证范围明确

* 测试场景完整

* 正常、边界、异常场景均已考虑

* Reset 场景完整

* Scoreboard 检查策略明确

* Reference Model 独立

* Assertion 规划完整

* Functional Coverage 规划完整

* Code Coverage 目标明确

* Formal/CDC/RDC 适用性已评估

* Regression 策略明确

* 验收标准明确

* Requirement Traceability 完整

* 文档已完成评审
