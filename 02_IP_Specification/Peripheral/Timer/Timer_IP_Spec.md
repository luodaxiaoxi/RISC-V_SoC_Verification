# APB Timer IP Specification

## 1. Document Information

| Item             | Description |
| ---------------- | ----------- |
| IP Name          | APB Timer (TIMER) |
| IP Abbreviation  | TIMER |
| IP ID            | IP_TIMER_001 |
| Document Version | V1.0 |
| RTL Version      | V1.0 |
| Author           | luoxiao |
| Reviewer         | TBD |
| Status           | Draft / Review / Approved |
| Creation Date    | 2026-12-31 |
| Last Modified    | 2026-12-31 |

### 1.1 Revision History

| Version | Date       | Author  | Description |
| ------- | ---------- | ------- | ----------- |
| V0.1    | 2026-12-30 | -       | Initial GPT V1.0 from-scratch specification (superseded). |
| V1.0    | 2026-12-31 | luoxiao | Regenerated from the reused APB Timer RTL `04_RTL/peripheral/timer.v`. Describes the actual 4-channel 32-bit APB timer implementation (LOAD_COUNT / CURRENT_VALUE / CTRL / INT_CLEAR / INT_STATUS per channel, global TIMER_INT / CLEAR_ALL / RAW_STATUS). Removes the unimplemented GPT features (reload shadow/commit, 64-bit counter, snapshot, pending counter, error status, 0x40 channel stride). |

### 1.2 Reference Documents

| Document | Version | Description |
| -------- | ------- | ----------- |
| `04_RTL/peripheral/timer.v` | V1.0 | Timer RTL implementation (source of truth for this spec) |
| `03_Register_Specification/Register_Spec/Timer_V1.0_Register_Form.xlsx` | V1.0 | Register form (address map, field detail, bit map) |
| `00_Project_Management/10_项目编码规范等/IP_Specification_Template.md` | - | IP spec template |
| `02_IP_Specification/IP_SPEC生成原则.md` | - | IP spec generation principles |
| SoC Integration Specification | - | System-level bus/clock/interrupt integration (not part of this IP spec) |

***

## 2. IP Overview

### 2.1 IP Description

APB Timer (TIMER) 是一个面向片上系统的通用可编程定时器 IP，包含 **4 个相互独立的 32-bit 递减计数通道**。
每个通道提供：

- 32-bit 重载值寄存器（LOAD_COUNT）
- 32-bit 当前计数值寄存器（CURRENT_VALUE）
- 3-bit 控制寄存器（EN / MODE / INT_MASK）
- 中断状态（INT_STATUS）与读清零寄存器（INT_CLEAR）
- 独立的中断输出 `timer_int[n]`

IP 通过一个 **APB 从接口**（无 PREADY/PSLVERR，零等待）进行寄存器访问。4 个通道共享同一套 APB
寄存空间，并提供全局的 4-bit 中断汇总（TIMER_INT）、原始中断状态（RAW_STATUS）和全局读清零
（CLEAR_ALL）寄存器。

本 IP 为可复用既有 RTL（`04_RTL/peripheral/timer.v`）的规格化描述，替代早期从零设计的 GPT V1.0 规划版本。

### 2.2 IP Features

| No. | Feature | Description |
| --- | ------- | ----------- |
| 1   | 4 独立通道 | Channel 1 ~ Channel 4，完全独立计数与中断 |
| 2   | 32-bit 递减计数器 | 计数到 0 产生定时事件并重载 |
| 3   | 两种计数模式 | MODE=0：自由重载 0xFFFF_FFFF；MODE=1：重载 LOAD_COUNT |
| 4   | 通道使能控制 | EN=0 停止计数（计数值保持）；EN=1 运行；0→1 装载初值 |
| 5   | 中断状态锁存 | 定时事件锁存到通道 raw 中断状态 |
| 6   | 独立中断屏蔽 | 每通道 INT_MASK 控制 `timer_int[n]` 输出 |
| 7   | 读清零 | 读通道 INT_CLEAR 清除该通道 raw 状态；读全局 CLEAR_ALL 清除所有通道 raw 状态 |
| 8   | 全局状态汇总 | 0xA0 TIMER_INT（屏蔽后状态）、0xA8 RAW_STATUS（原始锁存状态） |
| 9   | APB 从接口 | 32-bit 寄存器访问，setup/access 两拍完成，无等待/错误响应 |
| 10  | 异步低有效复位 | presetn 异步断言，寄存器/计数器复位到确定值 |

### 2.3 IP Block Diagram

```
                         +----------------------------------------------------+
                         |                     timer                          |
                         |                                                    |
  pclk  ---------------->|  +------------------+                              |
  presetn -------------->|  |  APB Slave       |       +-------------------+  |
  psel ----------------->|  |  (addr decode    |------>| Channel 1 counter |--+--> timer_int[0]
  penable -------------->|  |   paddr[7:2])    |       |  LOAD/CTRL/RAW    |  |    |
  pwrite --------------->|  |                  |       +-------------------+  |    |
  paddr[15:0] ---------->|  |  write: access   |                              |    |
  pwdata[31:0] --------->|  |  read : setup    |       +-------------------+  |    |
                         |  +------------------+------>| Channel 2 counter |--+--> timer_int[1]
  prdata[31:0] <---------|          ^                   +-------------------+  |    |
                         |          |                   ...                     |    |
                         |          |                   +-------------------+  |    |
                         |          +-------------------| Channel 4 counter |--+--> timer_int[3]
                         |                              +-------------------+       |
                         |   Global: TIMER_INT (0xA0), CLEAR_ALL (0xA4), RAW_STATUS (0xA8)
                         +----------------------------------------------------+
```

每个 Channel 内部结构（4 份相同）：

```
  APB write -> LOAD_COUNT[31:0]   CTRL[2:0] (INT_MASK, MODE, EN)
                   |                 |
                   v                 v
             +----------------------------------+
             |  counter[31:0]  (down counter)   |---> CURRENT_VALUE (RO)
             |  load on EN rising or count==0   |
             +------------------+---------------+
                                | terminal pulse (counter==0)
                                v
                       raw_int_status (sticky, latched when EN=1)
                                |
                                +--- AND (!INT_MASK) ---> timer_int[n]
```

### 2.4 IP Position in SoC

本 IP 为 APB 从设备，另输出 4 路中断信号。IP 在系统中的基地址、APB 互连、时钟源以及中断
路由（连接到哪个中断控制器、使用哪个中断号）属于系统集成信息，在 Interface Specification /
SoC Integration Specification 中定义，本文档不做绑定。

### 2.5 IP Boundary

| Included Features | Excluded Features |
| ----------------- | ----------------- |
| 4 通道 32-bit 递减定时器 | APB Master / APB Bridge / 总线互连 |
| APB 从寄存器接口（无 PREADY/PSLVERR） | 中断控制器及中断汇聚逻辑 |
| 通道使能/模式/屏蔽控制 | 时钟分频器 / 预分频器（prescaler） |
| 通道与全局中断状态、读清零 | 64-bit 计数器（原 GPT 规划的 L/H 拆分寄存器） |
| 全局中断汇总与 raw 状态 | Reload Shadow/Commit、Pending Counter、Error Status、Snapshot（早期 GPT 规划功能，已裁剪） |
| 异步复位 | 看门狗（Watchdog）功能、低功耗/时钟门控 |

***

## 3. Configuration and Parameters

当前 RTL 模块 `timer` **没有编译期参数（parameter）**，以下为固定架构常量：

| Item | Value | Description |
| ---- | ----- | ----------- |
| TIMER_CHANNEL_NUM | 4 (fixed) | 通道数量，固定 4 路 |
| COUNTER_WIDTH | 32-bit (fixed) | 递减计数器与重载值位宽 |
| CTRL_WIDTH | 3-bit (fixed) | EN / MODE / INT_MASK |
| REG_WIDTH | 32-bit (fixed) | 所有可访问寄存器数据位宽 |
| REG_ALIGN | 4 Bytes | 寄存器 4 字节对齐访问 |
| CHANNEL_STRIDE | 0x14 (20 Bytes) | 相邻通道寄存器组地址间隔 |
| ADDR_PORT_WIDTH | 16-bit | 输入端口 `paddr[15:0]`，内部仅译码 `paddr[7:2]` |
| ADDR_DECODE_WINDOW | 0x00 – 0xFF | 8-bit 相对偏移空间（见 5.1 地址映射） |

### 3.1 Configuration Constraints

1. 通道数量固定为 4，不支持裁剪；
2. 计数器位宽固定为 32-bit，不支持 64-bit 扩展；
3. 无软件可配置预分频器，计数节拍为 `pclk`；
4. 通道寄存器步长固定为 0x14（不是 0x40）；
5. 所有通道行为完全一致，共享参数固定。

### 3.2 Supported Configurations

- 唯一固定配置：4 通道、32-bit 计数器、APB 32-bit 数据宽度。

### 3.3 Unsupported Configurations

- 非 4 通道配置、非 32-bit 计数器配置不支持（RTL 无参数化实现）；
- 早期 GPT V1.0 规划中的 8–64-bit 计数器、Pending Counter 位宽参数等均不实现。

***

## 4. Functional Specification

### 4.0 Interface Summary

| Signal | Dir | Width | Description |
| ------ | --- | ----- | ----------- |
| `pclk` | I | 1 | APB 时钟，所有寄存器/计数器在该时钟上升沿更新 |
| `presetn` | I | 1 | 低有效复位，异步断言（`posedge pclk or negedge presetn`） |
| `psel` | I | 1 | APB 从设备选择 |
| `penable` | I | 1 | APB 访问阶段指示 |
| `pwrite` | I | 1 | 1=写，0=读 |
| `paddr` | I | 16 | APB 字节地址；内部仅使用 `paddr[7:2]` 作为字索引 |
| `pwdata` | I | 32 | APB 写数据 |
| `prdata` | O | 32 | APB 读数据（读周期返回） |
| `timer_int` | O | 4 | 4 通道中断输出；bit0=Channel1 … bit3=Channel4 |

说明：接口不实现 `PREADY` 与 `PSLVERR`（与 APB2/APB3 零等待从设备兼容），所有访问均在
setup + access 两个周期内完成，不产生总线错误响应。

### 4.1 Function Description

1. **计数功能**：每个通道包含一个 32-bit 递减计数器，每个 `pclk` 周期（EN=1 且非装载周期）减 1。
2. **初值装载**：以下两种情况在时钟上升沿装载计数器：
   - EN 上升沿（`EN=1 && EN_prev=0`，即通道从停止变为运行）；
   - 计数器当前值为 0（`counter == 0`，即计数到终点/重载）。
   装载值取决于 MODE：MODE=1 装载 `LOAD_COUNT`；MODE=0 装载 `0xFFFF_FFFF`。
3. **定时事件与中断**：计数器为 0 时内部产生 1 拍 `interrupt` 脉冲；当 EN=1 时锁存到通道
   `raw_int_status`（粘滞），并可通过 `timer_int[n] = raw_int_status && !INT_MASK` 输出。
4. **停止与重启**：EN=0 时计数器保持当前值不变；`raw_int_status` 强制清零；
   重新使能（EN 0→1）时按 MODE 重新装载初值。
5. **寄存器访问**：APB 写操作在 access 周期（`psel && pwrite && penable`）生效；
   APB 读操作数据在 setup 周期（`psel && !pwrite && !penable`）采样到 `prdata`，
   并在 access 周期由总线主设备读取。
6. **读清零副作用**：读通道 INT_CLEAR 或全局 CLEAR_ALL 时，对应 raw 中断状态被清除
   （详见 4.7 与 4.9）。

### 4.2 Functional Requirements

| Requirement ID | Function | Description | Priority |
| -------------- | -------- | ----------- | -------- |
| TIMER-001 | 通道独立计数 | 4 个通道各自拥有独立 LOAD_COUNT/CTRL/计数器/raw 状态，互不影响 | High |
| TIMER-002 | 递减计数 | EN=1 且 counter>0 时每 `pclk` 周期 counter-1 | High |
| TIMER-003 | EN 上升沿装载 | EN 0→1 后的第一个有效时钟沿按 MODE 装载初值 | High |
| TIMER-004 | 零值重载 | counter 计数到 0 时下一拍重载（MODE=1→LOAD_COUNT，MODE=0→0xFFFF_FFFF） | High |
| TIMER-005 | 定时事件脉冲 | counter==0 时内部产生单周期 interrupt 脉冲 | High |
| TIMER-006 | raw 状态锁存 | EN=1 时 interrupt 脉冲将 raw_int_status 置 1 并保持 | High |
| TIMER-007 | 中断屏蔽 | `timer_int[n] = raw_int_status[n] && !CTRL.INT_MASK` | High |
| TIMER-008 | 读清通道中断 | 读通道 INT_CLEAR（offset +0x0C）清除该通道 raw 状态 | High |
| TIMER-009 | 读清全部中断 | 读全局 CLEAR_ALL（0xA4）清除 4 个通道 raw 状态 | Medium |
| TIMER-010 | 全局状态寄存器 | 0xA0 返回屏蔽后中断向量，0xA8 返回原始锁存状态 | Medium |
| TIMER-011 | 停止保持 | EN=0 时计数器保持当前值；raw 状态被强制清 0 | High |
| TIMER-012 | 运行中改配置 | 运行中写 LOAD_COUNT/MODE 在下次重载时生效（无 shadow/commit、无错误标志） | Medium |
| TIMER-013 | APB 访问 | 写于 access 周期生效；读数据于 setup 周期采样、access 周期有效；无等待 | High |
| TIMER-014 | 地址译码 | 仅译码 `paddr[7:2]`；`paddr[1:0]` 忽略；高位不参与译码（存在镜像） | Medium |
| TIMER-015 | 保留位行为 | 保留位/未实现位读 0，写忽略（寄存器写只取有效低位） | High |
| TIMER-016 | 未映射访问 | 未映射偏移写忽略，读返回未定义（RTL 驱动 32'bx） | Low |
| TIMER-017 | 复位 | presetn=0 时各寄存器/计数器恢复复位值，timer_int=0 | High |
| TIMER-018 | 硬件置位优先 | 同周期新中断事件置位与读清零冲突时，raw 状态保持/变为 1（置位优先） | Medium |

### 4.3 Operating Flow

典型工作流程（以 Channel n，MODE=1 周期模式为例）：

1. 软件写 `LOAD_COUNT` = N（N ≥ 1）；
2. 软件写 `CTRL`：`INT_MASK`、`MODE=1`、`EN=1`（例如 0x3）；
3. 下一拍硬件在 EN 上升沿装载 `counter = N`；
4. 计数器每拍递减：N → N-1 → … → 1 → 0；
5. counter==0 的下一拍重载 `counter = N` 并产生单周期 interrupt 脉冲；
6. raw_int_status 在 interrupt 脉冲的下一拍（相对计数器装载再延迟一拍锁存路径）置 1；
   若 INT_MASK=0，则 `timer_int[n]` 拉高；
7. 软件读 `INT_CLEAR`（或 `CLEAR_ALL`）清除 raw 状态，`timer_int[n]` 拉低；
8. 之后每 `N+1` 个 `pclk` 周期重复一次定时事件（若软件每次及时清除，可观察到周期为
   N+1 拍的脉冲）。

### 4.4 State Machine

单通道行为可视为如下状态：

| State | Description | Entry Condition | Exit Condition |
| ----- | ----------- | --------------- | -------------- |
| DISABLED | EN=0，计数器保持，raw 状态为 0 | 复位后或写 CTRL.EN=0 | 写 CTRL.EN=1（进入 RUNNING 并装载） |
| RUNNING | EN=1，counter>0，每拍递减 | EN 0→1 装载后，或重载后 | counter 计数到 0（进入 TERMINAL）或写 EN=0 |
| TERMINAL/RELOAD | counter==0，产生 interrupt 脉冲并重载 | RUNNING 中 counter 减到 0 | 下一拍自动回到 RUNNING（MODE=0/1 对应装载值） |

说明：TERMINAL 为单周期状态，硬件自动重载，不需要软件干预；一旦 counter==0 且 EN=1
即触发 TIMER-004/005/006。

### 4.5 State Transition

1. **复位**：任意状态 → DISABLED（counter=0xFFFF_FFFF，raw=0，LOAD_COUNT=0，CTRL=0）。
2. **DISABLED → RUNNING**：写 CTRL.EN=1，经 `timer_enable_flop` 检测到上升沿后装载初值。
3. **RUNNING → DISABLED**：写 CTRL.EN=0；从下一拍起计数停止，raw 状态清零。
4. **RUNNING → TERMINAL → RUNNING**：counter==0 触发内部 interrupt 脉冲与自动重载；
   若此时软件写 CTRL.EN=0，则写操作生效后下一拍进入 DISABLED。
5. **MODE 修改**：运行中修改 MODE 不立即改变当前计数，仅在下次重载（counter==0 或
   EN 上升沿）时按新 MODE 装载。
6. **LOAD_COUNT 修改**：运行中修改 LOAD_COUNT 不立即改变当前计数，下次重载时使用新值。

### 4.6 Data Processing

- 计数器递减：`counter <= counter - 1`（32-bit 无符号递减，不产生异常）。
- 重载判定：`load_cnt_en = (EN && !EN_prev) || (counter == 0)`；
  `counter <= load_cnt_en ? (MODE ? LOAD_COUNT : 32'hFFFF_FFFF) : (EN ? counter - 1 : counter)`。
- 内部事件脉冲：`interrupt <= (counter == 0) ? 1'b1 : 1'b0`（寄存器输出，单周期）。
- raw 状态：`EN=1` 时若 `interrupt=1` 则置 1；否则若读清零命中则清 0；`EN=0` 时清 0。
- 中断输出：`timer_int[n] = raw_int_status[n] && !CTRL.INT_MASK`。

### 4.7 Concurrency Behavior

1. **硬件置位 vs 软件清零**：在同一 `pclk` 上升沿，若某通道既有新的定时事件置位
   （`interrupt=1`）又有读清零（INT_CLEAR 或 CLEAR_ALL），则 raw_int_status 置 1
   （硬件置位优先，RTL 中 `if(interrupt) raw<=1 else if(clear) raw<=0`）。
2. **写 CTRL.EN=0 与定时事件同拍**：写操作在时钟沿更新 `control_reg`；raw 状态更新使用
   更新前的 EN 值。因此禁用拍之后的下一个 `pclk` 沿 raw 状态清零（最多延迟 1 拍）。
3. **运行中写 LOAD_COUNT / MODE / INT_MASK**：
   - `INT_MASK` 立即生效于 `timer_int` 组合输出；
   - `LOAD_COUNT` 与 `MODE` 在下次重载时生效；
   - 运行中修改不产生任何错误标志（无 CFG_ERR/REL_ERR 机制）。
4. **多通道并发**：4 个通道完全独立，可同时运行；全局 `CLEAR_ALL` 读操作同时清除所有
   使能通道的 raw 状态（对同周期有新事件的通道，置位优先）。
5. **APB 写与读不可同时发生**：APB 协议单一访问；读清零与写寄存器互斥。

### 4.8 Backpressure Behavior

本 IP 无 `PREADY` 端口，APB 访问固定为 setup + access 两拍完成，不插入等待周期，
不存在 backpressure。计数器运行与 APB 访问并行，互不阻塞。

### 4.9 Error Handling

| Error ID | Error Condition | Expected Behavior | Recovery Method |
| -------- | --------------- | ----------------- | --------------- |
| ERR-001 | 访问未映射偏移（0x50–0x9C、0xAC–0xFF 等） | 写操作忽略（不修改任何寄存器）；读操作 RTL 默认驱动 `prdata = 32'bx`（未定义），软件不得依赖 | 软件只访问已定义寄存器；如需健壮性可在 Driver 层规避 |
| ERR-002 | LOAD_COUNT=0 且 MODE=1 | 计数器装载 0 后每拍满足 `counter==0`，interrupt 持续为 1、raw 持续置位（等效零周期定时），无错误标志 | 软件约束：MODE=1 时应保证 LOAD_COUNT ≥ 1 |
| ERR-003 | 写只读寄存器 / 写保留位 | 忽略（不产生副作用、不产生错误响应） | 软件不应依赖 |
| ERR-004 | 读只读清零寄存器（INT_CLEAR / CLEAR_ALL） | 返回 0；同时触发对应 raw 状态清除（读副作用） | 如需保留中断状态，避免误读这两个偏移 |
| ERR-005 | 通道未使能时读清零 | raw 状态本身已为 0（EN=0 强制清零），读操作无额外效果 | - |
| ERR-006 | 本 IP 无总线错误响应端口（无 PSLVERR） | 非法访问不会上报总线错误 | 由系统互连/软件规范约束 |

说明：本 IP 不实现独立的 ERR_STATUS / ERR_CLEAR 寄存器，也没有错误中断。

***

## 5. Register Specification

### 5.1 Register Map

寄存器偏移为 **IP 相对偏移**（32-bit 字对齐）。通道 n（n = 1..4）基地址：

`CH_BASE(n) = (n - 1) × 0x14`，即 Channel1=0x00，Channel2=0x14，Channel3=0x28，Channel4=0x3C。

| Offset | Register Name | Width | Access | Reset Value | Description |
| ------ | ------------- | ----- | ------ | ----------- | ----------- |
| 0x00 | LOAD_COUNT (Ch1) | 32 | RW | 0x00000000 | Channel 1 重载计数值 |
| 0x04 | CURRENT_VALUE (Ch1) | 32 | RO | 0xFFFFFFFF | Channel 1 当前计数值 |
| 0x08 | CTRL (Ch1) | 32 | RW | 0x00000000 | Channel 1 控制寄存器 |
| 0x0C | INT_CLEAR (Ch1) | 32 | RO (读清零) | 0x00000000 | Channel 1 中断清除（读副作用） |
| 0x10 | INT_STATUS (Ch1) | 32 | RO | 0x00000000 | Channel 1 屏蔽后中断状态 |
| 0x14–0x24 | Channel 2 寄存器组 | - | - | - | 布局同 Channel 1（+0x14 偏移） |
| 0x28–0x38 | Channel 3 寄存器组 | - | - | - | 布局同 Channel 1（+0x28 偏移） |
| 0x3C–0x4C | Channel 4 寄存器组 | - | - | - | 布局同 Channel 1（+0x3C 偏移） |
| 0x50–0x9C | 未映射 | - | - | - | 写忽略，读未定义（RTL 32'bx） |
| 0xA0 | TIMER_INT | 32 | RO | 0x00000000 | 全局 4 通道屏蔽后中断状态汇总 |
| 0xA4 | CLEAR_ALL | 32 | RO (读清零) | 0x00000000 | 全局中断清除（读副作用），读返回 0 |
| 0xA8 | RAW_STATUS | 32 | RO | 0x00000000 | 全局 4 通道原始锁存中断状态 |
| 0xAC–0xFF | 未映射 | - | - | - | 写忽略，读未定义（RTL 32'bx） |

各通道寄存器偏移（Channel n，n=1..4）：

| Channel | Base | LOAD_COUNT | CURRENT_VALUE | CTRL | INT_CLEAR | INT_STATUS |
| ------- | ---- | ---------- | ------------- | ---- | --------- | ---------- |
| Channel 1 | 0x00 | 0x00 | 0x04 | 0x08 | 0x0C | 0x10 |
| Channel 2 | 0x14 | 0x14 | 0x18 | 0x1C | 0x20 | 0x24 |
| Channel 3 | 0x28 | 0x28 | 0x2C | 0x30 | 0x34 | 0x38 |
| Channel 4 | 0x3C | 0x3C | 0x40 | 0x44 | 0x48 | 0x4C |

**地址译码说明（RTL 行为）**：

- 内部仅使用 `paddr[7:2]` 作为 6-bit 字索引；`paddr[1:0]` 被忽略；
- `paddr[15:8]` 不参与寄存器译码，因此寄存器块在所选 APB 窗口内每 0x100 字节镜像一次；
- 软件应只访问相对偏移 0x00–0xAB 的有效地址。

### 5.2 Register Field Definition

#### 5.2.1 LOAD_COUNT（通道偏移 +0x00）

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | +0x00 |
| Access      | RW |
| Reset Value | 0x00000000 |

| Register | Field | Bit Range | Access | Reset Value | Description |
| -------- | ----- | --------- | ------ | ----------- | ----------- |
| LOAD_COUNT | LOAD_COUNT | [31:0] | RW | 0x00000000 | 32-bit 重载计数值。MODE=1 时在 EN 上升沿及 counter==0 时装载到计数器；MODE=0 时不使用该值 |

说明：

- 写操作直接更新寄存器，无 shadow/commit 机制；
- 运行中写入的新值在下次重载时生效；
- 若 MODE=1 且 LOAD_COUNT=0，计数器装载 0 后持续满足零值条件（见 ERR-002）。

#### 5.2.2 CURRENT_VALUE（通道偏移 +0x04）

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | +0x04 |
| Access      | RO |
| Reset Value | 0xFFFFFFFF |

| Register | Field | Bit Range | Access | Reset Value | Description |
| -------- | ----- | --------- | ------ | ----------- | ----------- |
| CURRENT_VALUE | CURRENT_VALUE | [31:0] | RO | 0xFFFFFFFF | 当前 32-bit 计数器值（向下计数） |

说明：

- 写操作忽略；
- EN=0 时计数器保持当前值；
- 复位后值 0xFFFFFFFF。

#### 5.2.3 CTRL（通道偏移 +0x08）

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | +0x08 |
| Access      | RW |
| Reset Value | 0x00000000 |

| Register | Field | Bit Range | Access | Reset Value | Description |
| -------- | ----- | --------- | ------ | ----------- | ----------- |
| CTRL | Reserved | [31:3] | RO | 0 | 保留，读 0，写忽略 |
| CTRL | INT_MASK | [2] | RW | 0 | 中断输出屏蔽：0=允许 `timer_int[n]` 输出（raw 直接输出）；1=屏蔽 `timer_int[n]`（输出强制 0）。不影响计数和 raw 状态锁存 |
| CTRL | MODE | [1] | RW | 0 | 计数模式：0=自由模式（重载 0xFFFF_FFFF）；1=周期模式（重载 LOAD_COUNT） |
| CTRL | EN | [0] | RW | 0 | 通道使能：0=停止（计数值保持，raw 状态清零）；1=运行。0→1 上升沿会触发一次初值装载 |

说明：

- 读 CTRL 返回 `{29'b0, control_reg[2:0]}`；
- 写 CTRL 仅取 `pwdata[2:0]`，高位忽略；
- 运行中改 MODE 允许，下次重载生效；无错误状态寄存器；
- EN 由 1→0 后 raw 状态在下一拍清零（见 4.7）。

#### 5.2.4 INT_CLEAR（通道偏移 +0x0C）

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | +0x0C |
| Access      | RO（读清零副作用） |
| Reset Value | 0x00000000（读返回值恒为 0） |

| Register | Field | Bit Range | Access | Reset Value | Description |
| -------- | ----- | --------- | ------ | ----------- | ----------- |
| INT_CLEAR | Reserved | [31:0] | RO | 0 | 读返回 0；读取本寄存器（`psel && !pwrite` 且字索引=3）产生该通道 raw_int_status 清除脉冲 |

说明：

- 读清零仅在通道 EN=1 时有效（EN=0 时 raw 状态本身已被强制为 0）；
- 若清除同周期产生新的定时事件（interrupt=1），硬件置位优先，raw 保持 1；
- 写操作忽略；
- 由于 RTL 清除条件为 `psel && !pwrite`（不依赖 penable），APB setup 阶段即触发清除。

#### 5.2.5 INT_STATUS（通道偏移 +0x10）

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | +0x10 |
| Access      | RO |
| Reset Value | 0x00000000 |

| Register | Field | Bit Range | Access | Reset Value | Description |
| -------- | ----- | --------- | ------ | ----------- | ----------- |
| INT_STATUS | Reserved | [31:1] | RO | 0 | 保留，读 0，写忽略 |
| INT_STATUS | INT_STATUS | [0] | RO | 0 | 通道中断状态 = `raw_int_status && !INT_MASK`，与 `timer_int[n]` 同源 |

说明：读 INT_STATUS 返回 `{31'b0, timer_n_int_status}`；不清除 raw 状态。

#### 5.2.6 TIMER_INT（全局偏移 0xA0）

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0xA0 |
| Access      | RO |
| Reset Value | 0x00000000 |

| Register | Field | Bit Range | Access | Reset Value | Description |
| -------- | ----- | --------- | ------ | ----------- | ----------- |
| TIMER_INT | Reserved | [31:4] | RO | 0 | 保留，读 0 |
| TIMER_INT | TIMER_INT | [3:0] | RO | 0 | 4 通道中断输出汇总：bit0=Channel1 … bit3=Channel4，等于 `timer_int[3:0]` |

说明：读返回 `{28'b0, timer_int[3:0]}`，受各通道 INT_MASK 影响。

#### 5.2.7 CLEAR_ALL（全局偏移 0xA4）

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0xA4 |
| Access      | RO（读清零副作用） |
| Reset Value | 0x00000000（读返回值恒为 0） |

| Register | Field | Bit Range | Access | Reset Value | Description |
| -------- | ----- | --------- | ------ | ----------- | ----------- |
| CLEAR_ALL | Reserved | [31:0] | RO | 0 | 读返回 0；读取本寄存器（`psel && !pwrite` 且字索引=41）同时清除 4 个通道的 raw_int_status |

说明：对每个通道，若同周期出现新的 interrupt 脉冲，则置位优先；写操作忽略。

#### 5.2.8 RAW_STATUS（全局偏移 0xA8）

| Attribute   | Description |
| ----------- | ----------- |
| Offset      | 0xA8 |
| Access      | RO |
| Reset Value | 0x00000000 |

| Register | Field | Bit Range | Access | Reset Value | Description |
| -------- | ----- | --------- | ------ | ----------- | ----------- |
| RAW_STATUS | Reserved | [31:4] | RO | 0 | 保留，读 0 |
| RAW_STATUS | RAW_STATUS | [3:0] | RO | 0 | 4 通道原始锁存中断状态：bit0=Channel1 … bit3=Channel4，不受 INT_MASK 影响 |

### 5.3 Register Access Behavior

| Access Type | RTL 行为 |
| ----------- | -------- |
| RW | 读返回当前寄存器值；写（access 周期）直接更新寄存器；保留位读 0、写忽略 |
| RO | 读返回寄存器值；写忽略 |
| RO（读清零：INT_CLEAR / CLEAR_ALL） | 读返回 0，并在 `psel && !pwrite && 字索引匹配` 时产生清除脉冲；写忽略 |

**APB 访问时序（RTL 实现）**：

1. **写操作**：在 `psel && penable && pwrite` 的 `pclk` 上升沿，按 `paddr[7:2]` 更新对应寄存器；
2. **读操作**：在 setup 周期（`psel && !pwrite && !penable`）的 `pclk` 上升沿，将寄存器值
   寄存到 `prdata`；access 周期主设备读取 `prdata`；
3. **读清零副作用**：在 `psel && !pwrite`（setup 周期即可满足）且地址匹配时触发清除脉冲，
   与 `penable` 无关；
4. 本 IP 无 `PREADY`/`PSLVERR`，始终零等待完成，无总线错误。

### 5.4 Reserved Bit Behavior

- 所有保留位/未实现位读返回 0（除了未映射偏移的默认读行为，见 5.5）；
- 写保留位忽略；
- CTRL 仅低 3 位可写，`pwdata[31:3]` 忽略。

### 5.5 Illegal Access Behavior

| Illegal Case | Behavior |
| ------------ | -------- |
| 访问 0x50–0x9C、0xAC–0xFF 等未映射偏移（写） | 忽略，不修改任何寄存器 |
| 访问未映射偏移（读） | RTL `default` 分支使 `prdata` 在 setup 周期被驱动为 `32'bx`（未定义）；软件不得访问 |
| 写只读寄存器 | 忽略 |
| 写 INT_CLEAR / CLEAR_ALL | 忽略（仅读触发清除） |
| paddr[1:0] 非 0 | 被忽略（按字对齐译码） |
| paddr[15:8] 非 0 | 不参与译码，地址按每 256 字节镜像（集成/软件需注意） |

***

## 6. Clock and Reset Specification

### 6.1 Clock Definition

| Clock Name | Frequency | Description |
| ---------- | --------- | ----------- |
| `pclk` | 由系统集成定义（IP 不限定频率） | 唯一时钟；寄存器访问、计数器递减、状态锁存均在该时钟上升沿进行 |

### 6.2 Reset Definition

| Reset Name | Active Level | Reset Type | Description |
| ---------- | ------------ | ---------- | ----------- |
| `presetn` | Low | Asynchronous Assert / Asynchronous De-assert（RTL：`posedge pclk or negedge presetn`） | 主复位 |

### 6.3 Reset Behavior

复位（`presetn=0`）时：

| Item | Reset Value |
| ---- | ----------- |
| Channel n LOAD_COUNT | 0x00000000 |
| Channel n CURRENT_VALUE（counter） | 0xFFFF_FFFF |
| Channel n CTRL[2:0] | 3'b000（EN=0, MODE=0, INT_MASK=0） |
| Channel n raw_int_status | 0 |
| Channel n 内部 interrupt 脉冲寄存器 | 0 |
| 全局 timer_int[3:0] | 0 |
| prdata | 未复位（寄存器输出无 reset；首次有效读前置值不确定） |

所有写操作在复位有效期间被异步复位覆盖（不生效）。

### 6.4 Reset Recovery

复位释放后：

1. 4 个通道处于 DISABLED 状态（EN=0），计数器值 0xFFFF_FFFF，raw 状态为 0；
2. 软件需先配置 LOAD_COUNT / CTRL，再置 EN=1 启动；
3. 复位释放后无需额外初始化序列；`prdata` 在第一次有效 APB 读之前无定义（不检查）。

***

## 7. Interrupt Specification

| Interrupt Output | Source | Trigger Condition | Clear Condition |
| ---------------- | ------ | ----------------- | --------------- |
| `timer_int[0]` | Channel 1 | `raw_int_status[0] && !CTRL1.INT_MASK` | 读 Channel1 INT_CLEAR；读 CLEAR_ALL；EN=0；置 INT_MASK=1 |
| `timer_int[1]` | Channel 2 | `raw_int_status[1] && !CTRL2.INT_MASK` | 读 Channel2 INT_CLEAR；读 CLEAR_ALL；EN=0；置 INT_MASK=1 |
| `timer_int[2]` | Channel 3 | `raw_int_status[2] && !CTRL3.INT_MASK` | 读 Channel3 INT_CLEAR；读 CLEAR_ALL；EN=0；置 INT_MASK=1 |
| `timer_int[3]` | Channel 4 | `raw_int_status[3] && !CTRL4.INT_MASK` | 读 Channel4 INT_CLEAR；读 CLEAR_ALL；EN=0；置 INT_MASK=1 |

中断行为说明：

1. 中断输出为高有效电平：`timer_int[n] = raw_int_status[n] && !INT_MASK`（组合逻辑）；
2. 定时事件（counter==0 的内部 interrupt 脉冲）在 EN=1 时将 raw_int_status 置 1 并保持，
   直到软件清除、屏蔽或关闭通道；
3. INT_MASK 仅屏蔽输出，不影响计数与 raw 状态锁存；
4. 无 Pending Counter / 无中断计数；同周期多个定时事件对同一通道而言仅保持 raw=1；
5. 清除与新事件同周期发生时，置位优先（raw 仍为 1）；
6. 系统级中断号、中断控制器连接与极性转换由 SoC Integration Spec 定义，本 IP 仅输出
   4 路高有效电平中断。

***

## 8. Power Management Specification

### 8.1 Power Domain

N/A — 单电源域，无独立电源域划分。

### 8.2 Clock Gating

无内部时钟门控。系统集成可在 `pclk` 上做外部门控（但需保证寄存器访问与软件约定）。

### 8.3 Power Down Behavior

N/A — RTL 未实现低功耗/掉电模式。

### 8.4 Wakeup Behavior

N/A — 无低功耗唤醒机制。

### 8.5 Retention Behavior

N/A。

### 8.6 Isolation Behavior

N/A。

***

## 9. Performance Specification

| Item | Requirement | Description |
| ---- | ----------- | ----------- |
| APB Access | 2 个 `pclk` 周期（setup + access），零等待 | 无 PREADY 插入等待；无 PSLVERR |
| Counter Resolution | 1 `pclk` 周期 | 每个 `pclk` 递减 1 |
| Period (MODE=1) | `LOAD_COUNT + 1` 个 `pclk` 周期（LOAD_COUNT ≥ 1） | 从一次重载到下一次重载的稳定周期 |
| Period (MODE=0) | `2^32` 个 `pclk` 周期 | 重载 0xFFFF_FFFF 的溢出周期 |
| Maximum Throughput | 1 APB 访问 / 2 `pclk` 周期 | 由 APB setup+access 固定节拍决定 |
| Maximum Outstanding | N/A | APB 无需 outstanding 概念 |
| Buffer Depth | N/A | 无 FIFO；每个通道 1 个重载寄存器 + 1 个计数器 |
| Clock Frequency | 由系统集成定义 | IP 内部无频率相关逻辑 |

说明：上述周期按 RTL 结构计算；仿真验证需覆盖首次装载延迟与稳定周期。

***

## 10. Error and Exception Specification

本 IP 无错误状态寄存器、无错误中断、无总线错误响应（无 PSLVERR）。异常/边界行为如下：

| Error ID | Error Condition | Expected Behavior | Recovery Method |
| -------- | --------------- | ----------------- | --------------- |
| ERR-001 | 未映射偏移访问 | 写忽略；读返回未定义（32'bx） | 软件限定访问合法寄存器 |
| ERR-002 | MODE=1 且 LOAD_COUNT=0 | 计数器恒为 0，interrupt 持续为 1，raw 持续置位 | 软件保证 LOAD_COUNT ≥ 1 |
| ERR-003 | 写 RO / 保留位 | 忽略 | 无需恢复 |
| ERR-004 | 读 INT_CLEAR / CLEAR_ALL | 返回 0 并清除对应 raw 状态 | 属预期读副作用 |
| ERR-005 | 运行中修改 MODE/LOAD_COUNT | 下次重载生效，不报错 | 软件按需修改 |
| ERR-006 | EN=0 时中断状态 | raw 被强制清零，timer_int 输出为 0 | 属预期行为 |

***

## 11. Verification Requirements

| Requirement ID | Verification Requirement | Expected Result |
| -------------- | ------------------------ | --------------- |
| TIMER_VER_001 | 复位值检查（4 通道所有寄存器） | LOAD_COUNT=0, CURRENT_VALUE=0xFFFF_FFFF, CTRL=0, INT_STATUS=0, TIMER_INT=0, RAW_STATUS=0 |
| TIMER_VER_002 | LOAD_COUNT 读写 / 保留位行为 | 32-bit RW；CTRL 仅 [2:0] 可写，高位读 0 |
| TIMER_VER_003 | APB 读写时序检查 | 写于 access 周期生效；读数据在 access 周期有效；无等待周期 |
| TIMER_VER_004 | 地址译码检查 | 4 通道偏移与 0xA0/0xA4/0xA8 正确；paddr[7:2] 译码、paddr[1:0] 忽略 |
| TIMER_VER_005 | EN 0→1 装载检查 | MODE=1 装载 LOAD_COUNT；MODE=0 装载 0xFFFF_FFFF |
| TIMER_VER_006 | 递减计数检查 | EN=1 且 counter>0 时每拍减 1 |
| TIMER_VER_007 | 周期模式重载与周期检查 | MODE=1 时 counter 到 0 后重载 LOAD_COUNT；稳定周期 = LOAD_COUNT+1 |
| TIMER_VER_008 | 自由模式重载检查 | MODE=0 时 counter 到 0 后重载 0xFFFF_FFFF |
| TIMER_VER_009 | 中断 raw 锁存检查 | counter==0 事件在 EN=1 时使 raw_int_status=1 并保持 |
| TIMER_VER_010 | 中断屏蔽检查 | INT_MASK=1 时 timer_int[n]=0 但 raw 仍锁存；INT_MASK=0 时输出 raw |
| TIMER_VER_011 | 通道 INT_CLEAR 读清零检查 | 读通道偏移 +0x0C 清除该通道 raw；不影响其他通道 |
| TIMER_VER_012 | 全局 CLEAR_ALL 读清零检查 | 读 0xA4 清除全部通道 raw；与新的中断事件同周期时置位优先 |
| TIMER_VER_013 | 全局状态寄存器检查 | 0xA0 返回 timer_int[3:0]；0xA8 返回 raw 状态且不受 INT_MASK 影响 |
| TIMER_VER_014 | 停止/保持/重启检查 | EN=0 时 counter 保持、raw 清零；重新使能按 MODE 重新装载 |
| TIMER_VER_015 | 运行中修改 LOAD_COUNT/MODE | 当前计数不受影响，下次重载使用新值 |
| TIMER_VER_016 | 边界值检查 | LOAD_COUNT=1（周期 2）、LOAD_COUNT=0（ERR-002 行为） |
| TIMER_VER_017 | 通道独立性检查 | 4 通道同时运行、不同配置互不影响 |
| TIMER_VER_018 | 未映射/非法访问检查 | 未映射写忽略、读返回 X；写 RO 忽略 |
| TIMER_VER_019 | paddr 高位/低位忽略检查 | paddr[1:0] 非 0 访问同一寄存器；paddr[15:8] 镜像行为符合 RTL |
| TIMER_VER_020 | 复位中途检查 | 计数运行中复位立即回到 DISABLED 复位值 |

***

## 12. Assumptions and Constraints

### 12.1 Assumptions

1. `pclk` 为稳定单时钟，所有输入同步于 `pclk`（APB 主设备保证协议时序）；
2. `presetn` 异步断言有效，释放时序由系统复位逻辑保证；
3. APB 主设备按 setup + access 两拍访问，并在 access 周期采样 `prdata`；
4. 软件只访问本节定义的寄存器偏移，写入合法值。

### 12.2 Constraints

1. 固定 4 通道、32-bit 计数器、无编译期参数；
2. 无 shadow/commit：`LOAD_COUNT`/`MODE` 运行中修改在下一次重载生效；
3. 无 64-bit 计数、无 pending 计数、无 error 状态、无预分频；
4. 未映射偏移读返回未定义（32'bx），软件不得访问；
5. `paddr[15:8]` 不参与译码，寄存器块在 256 字节边界存在镜像，系统集成需保证地址窗口使用正确；
6. 低功耗特性 N/A（无时钟门控/电源域/retention/UPF 需求）。

### 12.3 Open Issues

| Issue ID | Description | Owner | Status |
| -------- | ----------- | ----- | ------ |
| OI-01 | RTL 读时序：`prdata` 在 setup 周期采样，在 access 周期（`penable=1`）的时钟沿被 RTL 置为 `32'bx`；APB 主设备必须在本拍采样完成（当前集成桥符合），规格保留该实现细节 | RTL owner | Open (documented) |
| OI-02 | 未映射偏移读返回 `32'bx` 而非确定的 0；如后续希望软件健壮，可考虑 RTL 改为返回 0 | RTL owner | Open |
| OI-03 | `paddr[15:8]` 未参与译码导致地址镜像；若后续集成扩展寄存器窗口，建议 RTL 增加高位译码 | RTL owner | Open |
| OI-04 | EN=0 强制清除 raw 状态（停止即清中断）；软件需知悉，不可依赖禁用后保留中断 | SW/RTL | Documented |
| OI-05 | LOAD_COUNT=0 且 MODE=1 时产生持续中断且无错误标志；建议软件约束 LOAD_COUNT ≥ 1 | SW | Documented |
| OI-06 | 早期 GPT V1.0 规划的 Shadow/Commit、64-bit 计数、Snapshot、Pending Counter、Error Status、0x40 通道步长在本 RTL 中均未实现，本规格已裁剪；旧文档/旧表单/旧 RTL（`04_RTL/peripheral/gpt/`）不应再作为本 IP 设计依据 | Architect | Closed in this spec |
| OI-07 | 首次中断相对于 EN 写操作存在装载+锁存延迟（装载 1 拍 + 计数 LOAD_COUNT 拍 + 锁存 2 拍）；spec 仅保证稳定周期公式 LOAD_COUNT+1，精确首拍延迟由 RTL 决定 | Verification | Documented |

***

## 13. Review Checklist

* [x] IP 功能边界明确
* [x] 功能需求均有唯一 ID（TIMER-001 ~ TIMER-018）
* [x] 参数和配置约束明确（固定架构，无 parameter）
* [x] 状态机和数据处理行为明确
* [x] 并发（置位 vs 清零、运行中改配置）行为明确
* [x] Backpressure 行为明确（APB 无等待）
* [x] 异常处理行为明确（无 PSLVERR、未映射访问、LOAD_COUNT=0 边界）
* [x] 寄存器定义完整（4 通道 + 3 全局寄存器）
* [x] Clock/Reset 行为明确
* [x] 中断行为已定义（4 路独立电平中断，屏蔽/清除）
* [x] 低功耗行为已标记 N/A
* [x] 性能指标明确（2 周期访问，周期公式）
* [x] 所有未决问题已记录（OI-01 ~ OI-07）
* [ ] 文档已完成评审（Reviewer 待填写）
