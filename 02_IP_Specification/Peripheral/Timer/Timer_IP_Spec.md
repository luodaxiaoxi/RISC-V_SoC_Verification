# General Purpose Timer Register Specification

| Attribute             | Description              |
| --------------------- | ------------------------ |
| IP Name               | General Purpose Timer    |
| IP Abbreviation       | GPT                      |
| IP ID                 | IP\_TIMER\_001           |
| IP Version            | V1.0                     |
| Document Version      | V1.0 Draft Rev.1         |
| Document Status       | Frozen Baseline          |
| Register Width        | 32-bit                   |
| Address Alignment     | 4 Bytes                  |
| Channel Number        | 4                        |
| Counter Width         | 32-bit default, 8–64-bit |
| Pending Counter Width | 4-bit default            |
| Endianness            | Little Endian            |

***

# 1. Overview

## 1.1 Purpose

本文档定义 General Purpose Timer（GPT）IP 的寄存器映射、寄存器字段、访问属性、复位值及软件访问行为。

本文档作为 GPT V1.0 的 Register Specification，供以下设计工作使用：

* RTL Register File Design

* Timer Control Logic Design

* Firmware Driver Development

* UVM RAL Model Development

* Verification Plan Development

## 1.2 Register Design Principles

1. GPT 包含 4 个独立 Channel。

2. 每个 Channel 拥有独立的寄存器地址空间。

3. 所有寄存器宽度为 32-bit。

4. 64-bit Counter 和 Reload Value 采用两个 32-bit 寄存器映射。

5. Reload Shadow 必须通过 COMMIT 提交。

6. Active Reload 只允许硬件更新。

7. Counter 只允许硬件更新。

8. Pending Counter 只允许硬件更新。

9. Pending Acknowledge 采用 WO 方式。

10. Error Status 采用 RO 方式，Error Clear 采用 W1C 方式。

11. 64-bit Counter 支持 Snapshot，保证软件读取一致性。

12. Reserved 位读 0，写入忽略。

## 1.3 Access Type

| Access   | Description              |
| -------- | ------------------------ |
| RW       | Read / Write             |
| RO       | Read Only                |
| WO       | Write Only               |
| W1C      | Write 1 to Clear         |
| Reserved | Read as 0, Write Ignored |

# 2. Register Address Map

## 2.1 Channel Address Space

每个 Channel 分配 0x40 Bytes 地址空间。

| Channel   | Base Address | Address Range |
| --------- | ------------ | ------------- |
| Channel 0 | 0x000        | 0x000–0x03F   |
| Channel 1 | 0x040        | 0x040–0x07F   |
| Channel 2 | 0x080        | 0x080–0x0BF   |
| Channel 3 | 0x0C0        | 0x0C0–0x0FF   |

地址计算公式：

`REGISTER_ADDR = CHANNEL_BASE + REGISTER_OFFSET`

## 2.2 Register Summary

| Offset | Register Name     | Access | Description                 |
| ------ | ----------------- | ------ | --------------------------- |
| 0x00   | CTRL              | RW     | Channel Control             |
| 0x04   | STATUS            | RO     | Channel Status              |
| 0x08   | RELOAD\_SHADOW\_L | RW     | Reload Shadow Low           |
| 0x0C   | RELOAD\_SHADOW\_H | RW     | Reload Shadow High          |
| 0x10   | ACTIVE\_RELOAD\_L | RO     | Active Reload Low           |
| 0x14   | ACTIVE\_RELOAD\_H | RO     | Active Reload High          |
| 0x18   | COUNTER\_L        | RO     | Counter Low                 |
| 0x1C   | COUNTER\_H        | RO     | Counter High                |
| 0x20   | INT\_EN           | RW     | Interrupt Enable            |
| 0x24   | PENDING\_CNT      | RO     | Pending Event Count         |
| 0x28   | PENDING\_ACK      | WO     | Pending Event Acknowledge   |
| 0x2C   | ERR\_STATUS       | RO     | Error Status                |
| 0x30   | ERR\_CLEAR        | WO     | Error Status Clear          |
| 0x34   | RELOAD\_COMMIT    | WO     | Reload Configuration Commit |
| 0x38   | COUNTER\_SNAPSHOT | WO     | Counter Snapshot Request    |
| 0x3C   | RESERVED          | -      | Reserved                    |

## 2.3 Register Address Calculation Example

以 Channel 2 为例：

| Register          | Offset | Absolute Address |
| ----------------- | ------ | ---------------- |
| CTRL              | 0x00   | 0x080            |
| STATUS            | 0x04   | 0x084            |
| RELOAD\_SHADOW\_L | 0x08   | 0x088            |
| RELOAD\_SHADOW\_H | 0x0C   | 0x08C            |
| ACTIVE\_RELOAD\_L | 0x10   | 0x090            |
| ACTIVE\_RELOAD\_H | 0x14   | 0x094            |
| COUNTER\_L        | 0x18   | 0x098            |
| COUNTER\_H        | 0x1C   | 0x09C            |
| INT\_EN           | 0x20   | 0x0A0            |
| PENDING\_CNT      | 0x24   | 0x0A4            |
| PENDING\_ACK      | 0x28   | 0x0A8            |
| ERR\_STATUS       | 0x2C   | 0x0AC            |
| ERR\_CLEAR        | 0x30   | 0x0B0            |
| RELOAD\_COMMIT    | 0x34   | 0x0B4            |
| COUNTER\_SNAPSHOT | 0x38   | 0x0B8            |

# 3. Register Field Definition

## 3.1 CTRL Register

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0x00        |
| Access      | RW          |
| Reset Value | 0x00000000  |

### Bit Definition

| Bit  | Field    | Access | Reset | Description        |
| ---- | -------- | ------ | ----- | ------------------ |
| 31:2 | Reserved | RO     | 0     | Reserved           |
| 1    | MODE     | RW     | 0     | Timer Working Mode |
| 0    | ENABLE   | RW     | 0     | Timer Enable       |

### MODE Encoding

| Value | Mode     | Description          |
| ----- | -------- | -------------------- |
| 0     | One-shot | Single timer event   |
| 1     | Periodic | Periodic timer event |

### ENABLE Encoding

| Value | Description    |
| ----- | -------------- |
| 0     | Timer Disabled |
| 1     | Timer Enabled  |

### Functional Description

1. ENABLE = 1 时启动 Timer Channel。

2. ENABLE = 0 时停止 Timer Channel。

3. Timer Disable 后 Counter 清零。

4. One-shot Event 产生后，硬件自动清除 ENABLE。

5. Timer Running 期间不允许修改 MODE。

6. Running 期间修改 MODE 时，原 MODE 保持不变，并置位 CFG\_ERR。

7. Reload Value 非法时，不允许启动 Timer，并置位 REL\_ERR。

8. Timer 启动时，必须装载有效的 Active Reload Value。

9. 软件通过 ENABLE = 0 停止 Timer。

当 Channel Running 时，软件写入 CTRL 且 ENABLE = 1：

* MODE 与当前配置相同：允许保持运行。

* MODE 与当前配置不同：MODE 写入被忽略，置位 CFG\_ERR。

## 3.2 STATUS Register

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0x04        |
| Access      | RO          |
| Reset Value | 0x00000000  |

### Bit Definition

| Bit  | Field           | Access | Reset | Description            |
| ---- | --------------- | ------ | ----- | ---------------------- |
| 31:3 | Reserved        | RO     | 0     | Reserved               |
| 2    | RELOAD\_PENDING | RO     | 0     | Reload Update Pending  |
| 1    | SNAP\_VALID     | RO     | 0     | Snapshot Valid         |
| 0    | BUSY            | RO     | 0     | Channel Running Status |

### Field Description

**BUSY**

* 0：Channel IDLE。

* 1：Channel RUNNING。

**SNAP\_VALID**

* 0：尚未产生有效 Snapshot。

* 1：Snapshot Data 有效。

**RELOAD\_PENDING**

* 0：不存在等待生效的 Reload Configuration。

* 1：存在已经提交但尚未应用的 Reload Configuration。

## 3.3 RELOAD\_SHADOW\_L Register

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0x08        |
| Access      | RW          |
| Reset Value | 0x00000000  |

### Bit Definition

| Bit  | Field                 | Access | Description              |
| ---- | --------------------- | ------ | ------------------------ |
| 31:0 | RELOAD\_SHADOW\[31:0] | RW     | Reload Shadow Low 32-bit |

功能要求：

1. 软件通过该寄存器配置 Reload Shadow 低 32 位。

2. 写入操作只更新 Shadow Register。

3. 写入操作本身不更新 Active Reload。

4. 软件需要通过 RELOAD\_COMMIT 提交配置。

## 3.4 RELOAD\_SHADOW\_H Register

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0x0C        |
| Access      | RW          |
| Reset Value | 0x00000000  |

### Bit Definition

| Bit  | Field                  | Access | Description               |
| ---- | ---------------------- | ------ | ------------------------- |
| 31:0 | RELOAD\_SHADOW\[63:32] | RW     | Reload Shadow High 32-bit |

功能要求：

1. 软件通过该寄存器配置 Reload Shadow 高 32 位。

2. COUNTER\_WIDTH 小于等于 32 时，该寄存器不实现有效字段。

3. 未实现字段读 0，写入忽略。

4. COUNTER\_WIDTH 大于 32 时，高位有效范围由 COUNTER\_WIDTH 决定。

## 3.5 ACTIVE\_RELOAD\_L Register

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0x10        |
| Access      | RO          |
| Reset Value | 0x00000000  |

| Bit  | Field                 | Access | Description              |
| ---- | --------------------- | ------ | ------------------------ |
| 31:0 | ACTIVE\_RELOAD\[31:0] | RO     | Active Reload Low 32-bit |

功能要求：

1. 软件只允许读取。

2. Active Reload 由硬件更新。

3. 不允许软件直接修改 Active Reload。

4. Active Reload 表示当前实际生效的定时周期。

## 3.6 ACTIVE\_RELOAD\_H Register

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0x14        |
| Access      | RO          |
| Reset Value | 0x00000000  |

| Bit  | Field                  | Access | Description               |
| ---- | ---------------------- | ------ | ------------------------- |
| 31:0 | ACTIVE\_RELOAD\[63:32] | RO     | Active Reload High 32-bit |

COUNTER\_WIDTH 小于等于 32 时，读 0。

## 3.7 COUNTER\_L Register

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0x18        |
| Access      | RO          |
| Reset Value | 0x00000000  |

| Bit  | Field          | Access | Description        |
| ---- | -------------- | ------ | ------------------ |
| 31:0 | COUNTER\[31:0] | RO     | Counter Low 32-bit |

功能要求：

1. 软件只允许读取。

2. Counter 由硬件控制。

3. Counter 采用向下计数。

4. Counter 达到 1 时产生 Event。

5. Disable 后 Counter 清零。

6. Counter 采用 Snapshot 数据读取机制，详见 COUNTER\_SNAPSHOT。

## 3.8 COUNTER\_H Register

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0x1C        |
| Access      | RO          |
| Reset Value | 0x00000000  |

| Bit  | Field           | Access | Description         |
| ---- | --------------- | ------ | ------------------- |
| 31:0 | COUNTER\[63:32] | RO     | Counter High 32-bit |

COUNTER\_WIDTH 小于等于 32 时，读 0。

## 3.9 INT\_EN Register

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0x20        |
| Access      | RW          |
| Reset Value | 0x00000000  |

| Bit  | Field    | Access | Reset | Description      |
| ---- | -------- | ------ | ----- | ---------------- |
| 31:1 | Reserved | RO     | 0     | Reserved         |
| 0    | INT\_EN  | RW     | 0     | Interrupt Enable |

功能要求：

* 0：禁止 IRQ 输出。

* 1：允许 IRQ 输出。

* 不影响 Counter 计数。

* 不影响 Event 产生。

* 不影响 Pending Counter 更新。

IRQ 逻辑：

`IRQ = (PENDING_CNT != 0) && INT_EN`

V1.0 不支持独立的 Overflow IRQ。

## 3.10 PENDING\_CNT Register

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0x24        |
| Access      | RO          |
| Reset Value | 0x00000000  |

### Bit Definition

| Bit                       | Field        | Access | Description         |
| ------------------------- | ------------ | ------ | ------------------- |
| 31:PENDING\_COUNT\_WIDTH  | Reserved     | RO     | 0                   |
| PENDING\_COUNT\_WIDTH-1:0 | PENDING\_CNT | RO     | Pending Event Count |

功能要求：

1. Timer Event 发生时加 1。

2. 有效 Acknowledge 时减 1。

3. 最大值为 `2^PENDING_COUNT_WIDTH - 1`。

4. 达到最大值后采用饱和计数。

5. 溢出时置位 PEND\_OVF。

6. 不允许下溢。

7. 不允许回绕。

8. Event 与 Acknowledge 同周期发生时，按照 Event 优先规则处理。

## 3.11 PENDING\_ACK Register

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0x28        |
| Access      | WO          |
| Reset Value | N/A         |

### Bit Definition

| Bit  | Field    | Access | Description           |
| ---- | -------- | ------ | --------------------- |
| 31:1 | Reserved | -      | Reserved              |
| 0    | ACK      | WO     | Acknowledge One Event |

操作定义：

| Write Value | Description           |
| ----------- | --------------------- |
| 0           | No Operation          |
| 1           | Acknowledge One Event |

功能要求：

1. ACK = 1 时确认一个 Pending Event。

2. Pending Counter 大于 0 时减 1。

3. Pending Counter 为 0 时保持不变。

4. 不支持一次清除多个 Pending Event。

5. 不清除 PEND\_OVF。

6. 同周期 Event 与 ACK 发生时，Event 优先。

## 3.12 ERR\_STATUS Register

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0x2C        |
| Access      | RO          |
| Reset Value | 0x00000000  |

### Bit Definition

| Bit  | Field     | Access | Reset | Description                |
| ---- | --------- | ------ | ----- | -------------------------- |
| 31:3 | Reserved  | RO     | 0     | Reserved                   |
| 2    | PEND\_OVF | RO     | 0     | Pending Counter Overflow   |
| 1    | CFG\_ERR  | RO     | 0     | Configuration Error        |
| 0    | REL\_ERR  | RO     | 0     | Reload Configuration Error |

功能要求：

**REL\_ERR**

以下情况置位：

* 提交的 Reload Value 为 0。

* 提交的 Reload Value 超出 COUNTER\_WIDTH 可表示范围。

* 启动 Timer 时不存在有效 Active Reload。

**CFG\_ERR**

以下情况置位：

* Timer Running 期间尝试修改 MODE。

**PEND\_OVF**

以下情况置位：

* Pending Counter 已达到最大值。

* 新 Timer Event 到来，导致无法继续记录未确认事件数量。

所有错误状态均为 Sticky Status。

## 3.13 ERR\_CLEAR Register

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0x30        |
| Access      | WO          |
| Reset Value | N/A         |

### Bit Definition

| Bit  | Field          | Access | Description               |
| ---- | -------------- | ------ | ------------------------- |
| 31:3 | Reserved       | -      | Reserved                  |
| 2    | PEND\_OVF\_CLR | WO     | Clear Pending Overflow    |
| 1    | CFG\_ERR\_CLR  | WO     | Clear Configuration Error |
| 0    | REL\_ERR\_CLR  | WO     | Clear Reload Error        |

采用 W1C 机制：

| Write Value | Description                |
| ----------- | -------------------------- |
| 0           | No Operation               |
| 1           | Clear Corresponding Status |

功能要求：

1. 每个错误状态独立清除。

2. 清除 PEND\_OVF 不影响 Pending Counter。

3. 清除 CFG\_ERR 不影响 MODE。

4. 清除 REL\_ERR 不影响 Active Reload。

5. 软件不得直接写 ERR\_STATUS。

当硬件置位和软件清除同周期发生时，硬件置位优先。

## 3.14 RELOAD\_COMMIT Register

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0x34        |
| Access      | WO          |
| Reset Value | N/A         |

### Bit Definition

| Bit  | Field    | Access | Description          |
| ---- | -------- | ------ | -------------------- |
| 31:1 | Reserved | -      | Reserved             |
| 0    | COMMIT   | WO     | Commit Reload Shadow |

操作定义：

| Write Value | Description          |
| ----------- | -------------------- |
| 0           | No Operation         |
| 1           | Commit Reload Shadow |

### Functional Description

RELOAD\_COMMIT 用于提交完整 Reload Shadow 配置。

软件写入 RELOAD\_SHADOW\_L/H 后，必须写入 COMMIT = 1 才能使配置生效。

**Channel Disabled 时：**

1. 硬件读取完整 Shadow Value。

2. 检查 Reload Value 是否合法。

3. 合法时更新 Active Reload。

4. 非法时保持原 Active Reload 不变。

5. 非法时置位 REL\_ERR。

6. 不合法的配置不得启动 Timer。

**Channel Running 时：**

1. 软件提交 Reload Shadow。

2. 硬件检查完整 Shadow Value。

3. 合法时将其保存到 Pending Reload Register。

4. 当前计数周期继续使用原 Active Reload。

5. 下一次 Timer Event 发生时，将 Pending Reload 更新到 Active Reload。

6. Event 与 Active Reload 更新在同一个时钟沿执行。

7. 下一周期使用新的 Active Reload。

### Multiple Commit Handling

当 Running 状态下多次执行 COMMIT：

* 每次 COMMIT 均检查对应的完整 Shadow Value。

* 最后一次成功提交的合法值覆盖之前尚未生效的 Pending Reload。

* 非法提交不得破坏之前已经提交的有效 Pending Reload。

* RELOAD\_PENDING 保持有效，直到配置真正生效。

### Commit Priority

如果 COMMIT 和 Timer Event 在同一个时钟周期发生：

* 当前 Event 使用此前已经提交的 Pending Reload（如果存在）。

* 本周期新提交的配置进入 Pending Reload。

* 新配置在后续有效边界生效。

对于 One-shot Mode，如果 COMMIT 与完成 Event 同周期发生，新配置保留为 Pending Reload，并在下一次启动时应用。

### Reload Value Validation

合法条件：

`RELOAD_VALUE != 0`

并且：

`RELOAD_VALUE <= (2^COUNTER_WIDTH - 1)`

对于 COUNTER\_WIDTH = 64，最大值为 64'hFFFF\_FFFF\_FFFF\_FFFF。

## 3.15 COUNTER\_SNAPSHOT Register

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0x38        |
| Access      | WO          |
| Reset Value | N/A         |

### Bit Definition

| Bit  | Field     | Access | Description              |
| ---- | --------- | ------ | ------------------------ |
| 31:1 | Reserved  | -      | Reserved                 |
| 0    | SNAP\_REQ | WO     | Counter Snapshot Request |

操作定义：

| Write Value | Description             |
| ----------- | ----------------------- |
| 0           | No Operation            |
| 1           | Capture Current Counter |

### Functional Description

COUNTER\_SNAPSHOT 用于保证软件读取 64-bit Counter 时的数据一致性。

操作流程：

1. 软件写入 SNAP\_REQ = 1。

2. 硬件将当前 Counter 值锁存到 Snapshot Register。

3. 硬件置位 STATUS.SNAP\_VALID。

4. 软件读取 COUNTER\_L。

5. 软件读取 COUNTER\_H。

6. 两个寄存器返回同一次 Snapshot 的数据。

要求：

* Snapshot 操作不得影响 Timer 计数。

* Snapshot 操作不得影响 Event 产生。

* Snapshot 操作不得影响 Pending Counter。

* Snapshot 数据在下一次 Snapshot 请求前保持不变。

* Snapshot 有效时，COUNTER\_L/H 读取 Snapshot Data。

* Snapshot 无效时，COUNTER\_L/H 读取实时 Counter。

* Reset 后 SNAP\_VALID 清零。

* 每次新的 Snapshot 请求更新 Snapshot Data。

# 4. Reset Value Summary

| Register          | Reset Value |
| ----------------- | ----------- |
| CTRL              | 0x00000000  |
| STATUS            | 0x00000000  |
| RELOAD\_SHADOW\_L | 0x00000000  |
| RELOAD\_SHADOW\_H | 0x00000000  |
| ACTIVE\_RELOAD\_L | 0x00000000  |
| ACTIVE\_RELOAD\_H | 0x00000000  |
| COUNTER\_L        | 0x00000000  |
| COUNTER\_H        | 0x00000000  |
| INT\_EN           | 0x00000000  |
| PENDING\_CNT      | 0x00000000  |
| ERR\_STATUS       | 0x00000000  |
| Pending Reload    | 0x00000000  |
| Snapshot Data     | 0x00000000  |

WO 寄存器没有可读取的复位值。

复位后：

* 所有 Channel 进入 IDLE。

* ENABLE 清零。

* BUSY 清零。

* SNAP\_VALID 清零。

* RELOAD\_PENDING 清零。

* Pending Counter 清零。

* 所有 Error Status 清零。

* IRQ 输出无效。

# 5. Software Programming Model

## 5.1 One-shot Mode

```
/* Configure reload shadow */
GPT_CH0_RELOAD_SHADOW_L = 1000;
GPT_CH0_RELOAD_SHADOW_H = 0;

/* Commit reload configuration */
GPT_CH0_RELOAD_COMMIT = 1;

/* Configure one-shot mode */
GPT_CH0_CTRL = 0x00000000;

/* Enable interrupt */
GPT_CH0_INT_EN = 1;

/* Start timer */
GPT_CH0_CTRL = 0x00000001;

/* Wait for timer interrupt */

/* Acknowledge one event */
GPT_CH0_PENDING_ACK = 1;
```

## 5.2 Periodic Mode

```
/* Configure reload shadow */
GPT_CH0_RELOAD_SHADOW_L = 1000;
GPT_CH0_RELOAD_SHADOW_H = 0;

/* Commit reload configuration */
GPT_CH0_RELOAD_COMMIT = 1;

/* Configure periodic mode */
GPT_CH0_CTRL = 0x00000002;

/* Enable interrupt */
GPT_CH0_INT_EN = 1;

/* Start timer */
GPT_CH0_CTRL = 0x00000003;
```

## 5.3 Runtime Reload Update

```
/* Write new reload value */
GPT_CH0_RELOAD_SHADOW_L = 2000;
GPT_CH0_RELOAD_SHADOW_H = 0;

/* Commit new configuration */
GPT_CH0_RELOAD_COMMIT = 1;

/* New reload takes effect at next event boundary */
```

## 5.4 Counter Read

```
/* Request snapshot */
GPT_CH0_COUNTER_SNAPSHOT = 1;

/* Read stable counter value */
counter_low  = GPT_CH0_COUNTER_L;
counter_high = GPT_CH0_COUNTER_H;

/* Combine into 64-bit value */
counter_value = ((uint64_t)counter_high << 32)
                | counter_low;
```

## 5.5 Pending Event Acknowledge

```
pending = GPT_CH0_PENDING_CNT;

if (pending > 0) {
    GPT_CH0_PENDING_ACK = 1;
}
```

## 5.6 Error Status Clear

```
err = GPT_CH0_ERR_STATUS;

/* Clear all error flags */
GPT_CH0_ERR_CLEAR = 0x00000007;
```

# 6. Register Access Constraints

| ID            | Requirement                          |
| ------------- | ------------------------------------ |
| REG\_REQ\_001 | 所有寄存器宽度为 32-bit                      |
| REG\_REQ\_002 | 所有寄存器地址 4-byte 对齐                    |
| REG\_REQ\_003 | 4 个 Channel 地址空间独立                   |
| REG\_REQ\_004 | Reserved 位读 0、写忽略                    |
| REG\_REQ\_005 | Active Reload 仅支持 RO                 |
| REG\_REQ\_006 | Counter 仅支持 RO                       |
| REG\_REQ\_007 | Pending Counter 仅支持 RO               |
| REG\_REQ\_008 | Pending ACK 采用 WO                    |
| REG\_REQ\_009 | Error Clear 采用 WO/W1C 语义             |
| REG\_REQ\_010 | Reload Value 不允许为 0                  |
| REG\_REQ\_011 | 64-bit Reload Value 拆分为两个 32-bit 寄存器 |
| REG\_REQ\_012 | 64-bit Counter 支持 Snapshot           |
| REG\_REQ\_013 | Shadow Reload 必须通过 COMMIT 提交         |
| REG\_REQ\_014 | 非法 Reload 不得更新 Active Reload         |
| REG\_REQ\_015 | 运行期间 Reload 更新必须在 Event 边界生效         |
| REG\_REQ\_016 | 未实现的高位必须读 0                          |
| REG\_REQ\_017 | 软件不得直接修改硬件状态寄存器                      |
| REG\_REQ\_018 | 不同 Channel 之间不得相互影响                  |

# 7. Hardware and Software Priority

本节统一规定寄存器相关操作的优先级。

## 7.1 Timer Control Priority

同一个时钟周期内：

1. Reset。

2. Software Disable。

3. Hardware One-shot Complete。

4. Software Enable。

5. Normal Counter Operation。

说明：

* Reset 优先级最高。

* 软件 Disable 优先于计数和 Event。

* One-shot 完成时硬件自动清除 ENABLE。

* 软件 Enable 只能在合法 Reload 配置下生效。

* 软件不得通过同周期写入规避 One-shot 自动停止。

## 7.2 Pending Counter Priority

Event 和 Acknowledge 的更新规则：

| Event | ACK | Original Pending | New Pending |
| ----- | --- | ---------------- | ----------- |
| 0     | 0   | N                | N           |
| 1     | 0   | N                | N+1         |
| 0     | 1   | N, N>0           | N-1         |
| 0     | 1   | 0                | 0           |
| 1     | 1   | N, N>0           | N           |
| 1     | 1   | 0                | 1           |

当 Pending Counter 达到最大值且发生新 Event：

* Pending Counter 保持最大值。

* PEND\_OVF 置位。

## 7.3 Error Status Priority

硬件错误置位优先于软件 W1C 清除。

即：

* 同周期产生新错误并清除对应错误位时，最终状态保持 1。

* 没有新错误时，软件 W1C 正常清除状态。

# 8. Interrupt Architecture

每个 Channel 拥有独立 IRQ。

```
assign irq = (pending_cnt != 0) && int_en;
```

要求：

1. IRQ 由 Pending Counter 和 INT\_EN 共同决定。

2. PEND\_OVF 不单独触发 IRQ。

3. INT\_EN 不影响 Timer Event。

4. Pending Counter 非零时，IRQ 保持有效。

5. 软件确认一个 Event 后，如果 Pending Counter 仍非零，IRQ 继续有效。

# 9. Parameter Dependency

| Parameter             | Default | Legal Range | Description           |
| --------------------- | ------- | ----------- | --------------------- |
| TIMER\_CHANNEL\_NUM   | 4       | Fixed 4     | Channel Number        |
| COUNTER\_WIDTH        | 32      | 8–64        | Counter Width         |
| PENDING\_COUNT\_WIDTH | 4       | 1–32        | Pending Counter Width |

参数要求：

1. 所有参数在 elaboration 阶段确定。

2. TIMER\_CHANNEL\_NUM 固定为 4。

3. COUNTER\_WIDTH 不得小于 8。

4. COUNTER\_WIDTH 不得大于 64。

5. PENDING\_COUNT\_WIDTH 不得小于 1。

6. 未实现的 Counter 高位读 0。

7. 不同 Channel 使用相同参数配置。

# 10. Verification Requirements

寄存器级验证至少覆盖以下内容：

| Verification ID | Verification Item              |
| --------------- | ------------------------------ |
| GPT\_REG\_001   | 所有 Channel 地址映射检查              |
| GPT\_REG\_002   | CTRL 读写及复位检查                   |
| GPT\_REG\_003   | STATUS 状态检查                    |
| GPT\_REG\_004   | Reload Shadow 读写检查             |
| GPT\_REG\_005   | Reload Commit 合法配置检查           |
| GPT\_REG\_006   | Reload Commit 非法配置检查           |
| GPT\_REG\_007   | Active Reload 只读检查             |
| GPT\_REG\_008   | Counter 只读检查                   |
| GPT\_REG\_009   | 64-bit Reload 配置检查             |
| GPT\_REG\_010   | 64-bit Counter Snapshot 检查     |
| GPT\_REG\_011   | INT\_EN 读写检查                   |
| GPT\_REG\_012   | Pending Counter 更新检查           |
| GPT\_REG\_013   | Pending ACK 边界检查               |
| GPT\_REG\_014   | Pending Counter Overflow 检查    |
| GPT\_REG\_015   | Error Status Sticky 检查         |
| GPT\_REG\_016   | Error Clear W1C 检查             |
| GPT\_REG\_017   | Event 与 ACK 同周期检查              |
| GPT\_REG\_018   | Error Set 与 Clear 同周期检查        |
| GPT\_REG\_019   | Reload Commit 与 Event 同周期检查    |
| GPT\_REG\_020   | Software Disable 与 Event 同周期检查 |
| GPT\_REG\_021   | One-shot 自动清除 ENABLE 检查        |
| GPT\_REG\_022   | Channel 独立性检查                  |
| GPT\_REG\_023   | Reserved 位读写检查                 |
| GPT\_REG\_024   | 不同参数配置下的寄存器行为检查                |

# 11. Design Constraints

1. RTL 使用 Verilog-2001。

2. 所有寄存器更新采用同步时序逻辑。

3. 不允许使用组合逻辑产生时钟。

4. 4 个 Channel 必须保持独立。

5. 寄存器访问接口由独立 Interface Specification 定义。

6. 所有寄存器必须具有确定的复位行为。

7. 不允许未定义的寄存器访问副作用。

8. 64-bit 寄存器必须正确支持 32-bit 总线访问。

9. 所有 WO 操作必须采用明确的写入脉冲语义。

10. 所有硬件与软件并发操作必须遵循本规范定义的优先级。

# 12. Revision History

| Version          | Date       | Description                                                                                                                                                                                                                                                                                                           |
| ---------------- | ---------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| V1.0 Draft Rev.1 | 2026-12-30 | Initial Register Specification baseline. Defined four-channel address map, control/status registers, reload shadow/active registers, counter, pending event handling and error status. Added Reload Commit and Counter Snapshot mechanisms. Defined register access behavior and hardware/software update priorities. |
