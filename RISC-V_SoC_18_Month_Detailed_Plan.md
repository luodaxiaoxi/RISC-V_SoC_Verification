# RISC-V SoC 自主学习与验证项目计划（18个月）

> **项目定位：** RISC-V CPU-based SoC Integration and System
> Verification Platform\
> **版本：** V1.0\
> **周期：** 18个月\
> **项目性质：** 个人自主工程实践与面试作品\
> **核心方向：**
> SoC集成验证、总线子系统、CPU集成、系统级验证、低功耗验证及签核流程\
> **范围约束：**
> V1.0先完成不含DDR的完整SoC；不引入TM模块或交换机数据通路。DDR作为后续V2.0扩展。

------------------------------------------------------------------------

## 1. 项目目标与边界

### 1.1 总体目标

通过18个月的持续实践，搭建一套具有真实工程流程的RISC-V
SoC平台。项目不仅要实现RTL和UVM环境，还要形成从规格定义、架构评审、IP集成、验证计划、仿真回归、Coverage收敛，到Formal、CDC/RDC和最终Sign-off的完整闭环。

项目最终应具备以下能力：

-   能够阅读并审查成熟RISC-V CPU IP的规格和集成要求。
-   能够制定SoC架构、Address Map、Clock/Reset/Interrupt和Boot方案。
-   能够搭建可复用的SystemVerilog/UVM验证环境。
-   能够验证AXI互连、总线桥、片上存储、DMA、外设及系统级交互。
-   能够开展功能覆盖率、协议断言、Formal、CDC/RDC及压力验证。
-   能够输出可复查的验证证据、问题闭环记录和最终验证报告。

### 1.2 V1.0建议架构

-   **CPU：** 采用成熟的RISC-V CPU IP，不从零设计CPU。
-   **Interconnect：** AXI互连，Master数量和接口形态由选定CPU
    IP及DMA需求决定。
-   **片上存储：** Boot ROM、SRAM及相应控制逻辑/模型。
-   **DMA：** 用于验证CPU与总线、存储子系统之间的系统级数据搬运。
-   **低速外设：** UART、GPIO、Timer、Watchdog；SPI可作为可选扩展。
-   **总线桥：** 根据实际IP接口决定是否需要AXI-AHB、AHB-APB或AXI-APB桥。
-   **中断：** Interrupt Controller及外设中断源。
-   **时钟复位：** Clock/Reset Generator（CRG）及Reset Controller。
-   **低功耗：** 初步Power Domain、Isolation、Retention及Sleep/Wakeup。
-   **验证基础设施：** UVM环境、Reference
    Model、Scoreboard、SVA、Coverage、Regression和自动报告。

**架构约束：**

1.  不为了凑总线种类而强行加入AHB。如果选定IP没有AHB接口需求，可将AHB
    Bridge作为独立练习，不放入SoC主架构。
2.  不假设CPU只有一个AXI
    Master。必须根据CPU真实规格确认I/D接口、Cache、Debug、Outstanding、ID、原子操作等特性。
3.  CPU与DMA共享内存时，必须明确Cache一致性要求；如果CPU没有硬件一致性机制，应定义软件维护或非Cacheable区域策略。
4.  V1.0不接DDR PHY或DDR
    Controller，先用片上ROM/SRAM完成系统启动和功能闭环。
5.  MBIST属于可选的DFT集成边界专题，不是DDR开发的前置条件；若没有实际MBIST
    IP或DFT工具，可用抽象模型验证接口和控制行为。

### 1.3 后续V2.0：DDR扩展方向

V1.0完成后，再考虑DDR子系统，包括DDR4/DDR5基础架构、Controller、Bank/Row/Column管理、Scheduler、Timing约束（如tRCD/tRP/tRAS/tRFC）、Refresh、PHY/Training/Calibration、DDR
Memory Model，以及AXI到DDR的数据通路和CPU/DMA系统级验证。

------------------------------------------------------------------------

## 2. 工具与工程组织

### 2.1 工具类别

-   RTL：统一使用 Verilog。
-   验证：SystemVerilog、UVM、SVA。
-   仿真：使用已有商业仿真工具。
-   静态检查：Lint。
-   形式验证：已有Formal工具。
-   CDC/RDC：已有商业CDC/RDC工具。
-   寄存器生成：优先调研SystemRDL/PeakRDL；如有特殊需求，再补充Python脚本。
-   版本管理：Git。
-   自动化：Shell/Python脚本、Regression和报告生成。
-   文档：Markdown、Excel或项目协作工具。

### 2.2 建议目录结构
```
RISC-V_SoC_Verification/
│
├── 00_Project_Management/          # 项目管理
│   ├── 00_Project_Overview.md
│   ├── 01_18_Month_Plan.md
│   ├── 02_RISC-V_SoC_18_Month_Project_Tracker.xlsx
│   ├── 03_Weekly_Plan.md
│   ├── 04_Task_Tracking.xlsx
│   ├── 05_Bug_Tracking.xlsx
│   ├── 06_Risk_Tracking.xlsx
│   ├── 07_Change_Log.md
│   ├── 08_Meeting_Notes/
│   └── 09_Project_Retrospective/
│
├── 01_SoC_Architecture/             # SoC架构设计
│   ├── 00_SoC_Architecture_Spec.md
│   ├── 01_System_Block_Diagram/
│   ├── 02_Bus_Architecture.md
│   ├── 03_Address_Map.xlsx
│   ├── 04_Clock_Architecture.md
│   ├── 05_Reset_Architecture.md
│   ├── 06_Interrupt_Architecture.md
│   ├── 07_Boot_Architecture.md
│   ├── 08_Power_Architecture.md
│   ├── 09_IP_Integration_Matrix.xlsx
│   └── 10_Architecture_Review/
│
├── 02_IP_Specification/             # IP规格书
│   ├── CPU/
│   │   ├── CPU_IP_Overview.md
│   │   ├── CPU_Interface_Spec.md
│   │   └── CPU_Integration_Checklist.md
│   │
│   ├── Interconnect/
│   │   ├── AXI_Interconnect_Spec.md
│   │   └── Address_Decoder_Spec.md
│   │
│   ├── Bridge/
│   │   ├── AXI_APB_Bridge_Spec.md
│   │   └── AHB_APB_Bridge_Spec.md
│   │
│   ├── Memory/
│   │   ├── Boot_ROM_Spec.md
│   │   └── SRAM_Controller_Spec.md
│   │
│   ├── DMA/
│   │   └── DMA_Spec.md
│   │
│   ├── Peripheral/
│   │   ├── UART_Spec.md
│   │   ├── GPIO_Spec.md
│   │   ├── Timer_Spec.md
│   │   ├── Watchdog_Spec.md
│   │   └── SPI_Spec.md
│   │
│   ├── Interrupt/
│   │   └── Interrupt_Controller_Spec.md
│   │
│   ├── CRG/
│   │   └── Clock_Reset_Spec.md
│   │
│   └── Low_Power/
│       └── Low_Power_Controller_Spec.md
│
├── 03_Register_Specification/       # 寄存器规格
│   ├── Register_Spec/
│   │   ├── uart.rdl
│   │   ├── gpio.rdl
│   │   ├── timer.rdl
│   │   └── watchdog.rdl
│   │
│   ├── Generated_RTL/
│   ├── Generated_RAL/
│   ├── Generated_Document/
│   └── Scripts/
│
├── 04_RTL/                          # RTL设计代码
│   ├── common/
│   ├── cpu/
│   ├── interconnect/
│   ├── bridge/
│   ├── memory/
│   ├── dma/
│   ├── peripheral/
│   ├── interrupt/
│   ├── crg/
│   ├── low_power/
│   └── soc_top/
│
├── 05_Verification/                 # 验证工程
│   ├── 00_Verification_Plan/
│   │   ├── SoC_Verification_Plan.md
│   │   ├── Verification_Strategy.md
│   │   └── Verification_Environment_Spec.md
│   │
│   ├── 01_UVM_Environment/
│   │   ├── common/
│   │   ├── agent/
│   │   ├── env/
│   │   ├── scoreboard/
│   │   ├── reference_model/
│   │   └── virtual_sequencer/
│   │
│   ├── 02_Sequence/
│   │   ├── bus_sequence/
│   │   ├── memory_sequence/
│   │   ├── dma_sequence/
│   │   ├── interrupt_sequence/
│   │   └── soc_virtual_sequence/
│   │
│   ├── 03_Testcase/
│   │   ├── smoke_test/
│   │   ├── bus_test/
│   │   ├── memory_test/
│   │   ├── dma_test/
│   │   ├── interrupt_test/
│   │   ├── reset_test/
│   │   ├── power_test/
│   │   └── stress_test/
│   │
│   ├── 04_Assertion/
│   │   ├── axi_assertion/
│   │   ├── apb_assertion/
│   │   ├── reset_assertion/
│   │   └── soc_assertion/
│   │
│   ├── 05_Coverage/
│   │   ├── functional_coverage/
│   │   ├── protocol_coverage/
│   │   ├── cross_coverage/
│   │   └── coverage_plan.md
│   │
│   ├── 06_Testplan/
│   └── 07_Test_Report/
│
├── 06_Tools_and_Scripts/             # 工具及自动化脚本
│   ├── compile/
│   ├── simulation/
│   ├── regression/
│   ├── coverage/
│   ├── lint/
│   ├── formal/
│   ├── cdc/
│   ├── rdc/
│   ├── upf/
│   └── python/
│
├── 07_Regression_Result/             # 仿真回归结果
│   ├── smoke/
│   ├── module_regression/
│   ├── soc_regression/
│   ├── stress/
│   ├── seed_list/
│   └── regression_summary/
│
├── 08_Analysis_and_Signoff/          # 分析与签核
│   ├── 01_Lint_Report/
│   ├── 02_Formal_Report/
│   ├── 03_CDC_Report/
│   ├── 04_RDC_Report/
│   ├── 05_Coverage_Closure/
│   ├── 06_UPF_Report/
│   ├── 07_Bug_Closure/
│   ├── 08_Waiver_List/
│   └── 09_Final_Verification_Report/
│
├── 09_Documentation/                 # 项目技术总结
│   ├── 01_Project_Introduction.md
│   ├── 02_SoC_Architecture_Introduction.md
│   ├── 03_UVM_Environment_Introduction.md
│   ├── 04_Key_Verification_Cases.md
│   ├── 05_Key_Bug_Analysis.md
│   ├── 06_Coverage_Analysis.md
│   └── 07_Project_Summary.md
│
├── 10_Reference/                     # 参考资料
│   ├── CPU_IP_Document/
│   ├── AXI_Specification/
│   ├── AHB_Specification/
│   ├── APB_Specification/
│   ├── UVM_Reference/
│   └── Tool_User_Guide/
│
├── .gitignore
├── README.md
└── Makefile
```


### 2.3 AI协作边界

AI可以辅助生成架构/规格初稿、RTL、SVA初稿、脚本和报告整理，但不能代替工程判断。

**AI负责：**

-   根据明确的规格生成RTL初稿。
-   辅助编写SVA、测试代码和自动化脚本。
-   协助整理仿真日志、问题分析思路和报告初稿。

**项目负责人负责：**

-   决定架构和规格，审查所有假设。
-   审查AI生成的RTL、脚本和断言。
-   独立建立Reference Model，避免简单复制RTL实现逻辑。
-   制定Verification Plan、Test Plan和Coverage Plan。
-   运行工具、分析告警、判断问题是否真实、决定是否Waive。
-   对最终验证结论和Sign-off负责。

每次AI交付RTL，至少应同时提供：

-   RTL源码及Filelist。
-   IP Specification和Interface Specification。
-   Register Specification（如适用）。
-   基础测试及SVA初稿。
-   设计假设（Assumptions）。
-   已知问题（Known Issues）。
-   修改记录（Change Log）。

------------------------------------------------------------------------

## 3. 18个月详细执行计划

每个月均按"目标---任务---交付物---验收标准"管理。若某月未达到验收标准，应记录原因并调整后续排期，不应仅因月份结束就标记完成。

------------------------------------------------------------------------

## M1：工程规范与项目管理

### 目标

建立项目工程管理体系，为后续RTL、UVM和验证流程提供统一规范。

### 任务

1.  建立Git仓库、分支策略和项目目录结构。
2.  制定RTL命名、模块接口、参数、时钟和复位编码规范。
3.  制定SystemVerilog/UVM编码规范及组件职责约定。
4.  建立IP Specification、Interface Specification、Verification
    Plan、Test Case模板。
5.  建立Bug Tracking、需求追溯和月度Review模板。
6.  定义AI生成代码的Review清单、交付要求和版本管理流程。

### 交付物

-   `project_plan.md`
-   `rtl_coding_standard.md`
-   `uvm_coding_standard.md`
-   `specification_template.md`
-   `verification_plan_template.md`
-   `bug_tracking_template.md`
-   `requirement_tracking.xlsx`

### 验收标准

-   项目目录和Git流程可用。
-   RTL/UVM规范有初版且可执行。
-   每条需求有唯一ID，可追踪到测试和结果。
-   AI生成代码有明确的Review与验收流程。

------------------------------------------------------------------------

## M2：寄存器规格与自动生成

### 目标

建立统一的寄存器规格源，实现RTL、UVM
RAL和寄存器文档的自动生成或一致性检查。

### 任务

1.  调研SystemRDL/PeakRDL及其支持的生成链路。
2.  定义寄存器规格字段：地址、名称、字段位宽、Access、Reset
    Value、描述等。
3.  实现地址重叠、字段越界、属性非法等静态检查。
4.  从统一规格生成RTL Register File和UVM RAL。
5.  生成寄存器文档。
6.  建立RTL/RAL/Spec一致性检查。
7.  使用APB访问验证RW、RO、WO、W1C等常见属性。

### 交付物

-   Register Specification。
-   SystemRDL/PeakRDL调研记录和生成流程。
-   RTL Register File。
-   UVM RAL Model。
-   寄存器文档。
-   一致性检查脚本及测试报告。

### 验收标准

-   地址和字段定义合法。
-   RW/RO/WO/W1C行为符合规格。
-   Reset Value在规格、RTL和RAL之间一致。
-   自动生成流程可重复执行。

------------------------------------------------------------------------

## M3：RTL/UVM基础验证框架

### 目标

建立可复用的模块级UVM验证框架。

### 任务

1.  建立common_pkg、Interface、参数化模块模板。
2.  统一Clock/Reset使用方式和基础SVA规范。
3.  实现APB Agent：Sequencer、Driver、Monitor。
4.  建立base_test、base_env和基础Sequence。
5.  实现Scoreboard及独立参考寄存器模型。
6.  集成RAL Adapter/Predictor。
7.  建立Functional Coverage Collector。
8.  使用一个简单APB外设完成端到端验证。

### 交付物

-   RTL模板和UVM模板。
-   APB Agent。
-   Base Test/Env/Sequence。
-   Scoreboard和Coverage示例。
-   RAL Adapter/Predictor示例。
-   示例测试报告。

### 验收标准

-   APB Agent能够正常运行。
-   Monitor采样和Driver驱动职责清晰。
-   Scoreboard能够检查读写数据。
-   RAL访问成功。
-   测试可通过命令行选择。
-   Coverage能够采集并生成报告。

------------------------------------------------------------------------

## M4：仿真与Regression自动化

### 目标

实现从编译、仿真、回归到结果报告的自动化闭环。

### 任务

1.  统一Filelist和编译选项管理。
2.  实现编译脚本和单测运行脚本。
3.  管理Test、Seed、Timeout和仿真参数。
4.  自动提取PASS/FAIL并归档Log。
5.  实现Coverage Merge和报告生成。
6.  建立基础CI触发流程。
7.  集成Lint脚本和基础检查。

### 交付物

-   `compile.sh`
-   `run_sim.sh`
-   `run_regression.sh`
-   `merge_coverage.sh`
-   `generate_report.py`
-   Regression报告模板。
-   Lint运行脚本。

### 验收标准

-   一条命令可运行指定测试集。
-   能自动汇总PASS/FAIL。
-   支持Seed和Timeout管理。
-   失败测试能定位到对应Log。
-   Coverage结果可以合并和查看。

### 阶段Gate

完成"规格输入---RTL/RAL生成---编译---仿真---Coverage---报告"的基础工程闭环。

------------------------------------------------------------------------

## M5：SoC架构设计

### 目标

完成SoC V1.0架构设计，冻结主要模块边界和接口契约。

### 任务

1.  调研并选择成熟RISC-V CPU IP。
2.  审查CPU的ISA、I/D接口、Cache、Debug、Interrupt、Outstanding、ID及原子操作等规格。
3.  确定AXI Interconnect拓扑、Master/Slave数量及仲裁策略。
4.  确定Boot ROM、SRAM、DMA和APB外设地址空间。
5.  根据实际IP需求决定是否包含AHB及相应Bridge。
6.  定义Clock/Reset/Interrupt/Boot Architecture。
7.  明确CPU和DMA共享内存时的一致性策略。
8.  完成IP接口矩阵和架构评审。

### 交付物

-   SoC Architecture Specification。
-   CPU Integration Specification。
-   Address Map。
-   Bus Architecture。
-   Clock/Reset/Interrupt/Boot Specification。
-   IP Interface Matrix。

### 验收标准

-   模块连接关系明确。
-   地址空间无冲突。
-   CPU真实IP规格已审查。
-   Master/Slave、时钟域、复位域和接口行为明确。
-   架构不包含TM或DDR。

------------------------------------------------------------------------

## M6：SoC UVM验证环境

### 目标

搭建SoC级验证环境骨架，为后续IP集成和系统级验证做好准备。

### 任务

1.  建立soc_tb和soc_env。
2.  集成架构实际需要的AXI/AHB/APB Agent。
3.  建立Virtual Sequencer和基础Virtual Sequence。
4.  实现Memory Model。
5.  实现Address Map Model。
6.  建立SoC级Scoreboard和Coverage Collector。
7.  开发基础总线访问序列和错误响应检查。
8.  在CPU未集成前，使用BFM访问ROM/SRAM/APB Slave。

### 交付物

-   soc_tb。
-   soc_env。
-   Virtual Sequencer。
-   Bus Agent集成环境。
-   Memory Reference Model。
-   SoC Scoreboard。
-   Coverage Plan。

### 验收标准

-   BFM可访问ROM/SRAM/APB Slave。
-   地址译码和读写数据检查正确。
-   错误响应能够被检测。
-   CPU集成后仍可复用BFM进行子系统测试。

### 阶段Gate

SoC级UVM环境骨架可运行。

------------------------------------------------------------------------

## M7：AXI Interconnect

### 目标

完成AXI Interconnect的功能验证和关键协议/形式检查。

### 任务

1.  审查Interconnect参数、接口和地址映射配置。
2.  验证Address Decoder。
3.  验证Read/Write Arbitration。
4.  验证Read Data/Write Response Routing。
5.  验证Outstanding和ID管理。
6.  验证多Master并发访问。
7.  验证Burst、Backpressure、非法地址和错误响应。
8.  验证事务进行中Reset的行为。
9.  添加协议SVA并对关键仲裁/译码性质开展Formal。

### 交付物

-   Interconnect RTL及Interface Specification。
-   Verification Plan。
-   独立Reference Model。
-   SVA。
-   Test Cases和Coverage Model。
-   Formal报告。

### 验收标准

-   地址路由正确。
-   多Master并发时无事务串扰。
-   响应ID匹配。
-   Backpressure下无丢失、重复或乱序错误（符合协议允许行为）。
-   无未解释死锁。
-   关键Formal性质通过，未证明项有原因说明。

------------------------------------------------------------------------

## M8：AHB/APB Bridge及外设总线

### 目标

完成低速总线子系统及必要的协议桥验证。

### 任务

1.  根据M5架构决定是否需要AHB及Bridge。
2.  验证AXI-AHB、AHB-APB或AXI-APB桥接行为（按实际架构）。
3.  验证APB Decoder和外设地址映射。
4.  验证PREADY等待状态。
5.  验证PSLVERR和错误响应传递。
6.  验证连续访问、非法地址和异常事务。
7.  验证Bridge Reset和恢复行为。
8.  若存在异步时钟，运行CDC并分析跨域路径。

### 交付物

-   Bridge RTL/配置。
-   APB Subsystem。
-   Interface Specification。
-   Verification Plan/Test Cases。
-   SVA和Coverage报告。

### 验收标准

-   正常读写链路正确。
-   等待状态和错误响应传递正确。
-   连续访问和非法地址处理正确。
-   Reset后Bridge可恢复工作。
-   不因展示需要而强行增加无实际用途的AHB层级。

------------------------------------------------------------------------

## M9：CPU集成

### 目标

将成熟RISC-V CPU IP集成到SoC，并完成主要接口验证。

### 任务

1.  完成CPU IP配置和集成规格审查。
2.  连接CPU Clock/Reset、总线和Interrupt接口。
3.  按需实现Bus Adapter或协议转换。
4.  验证CPU访问Boot ROM、SRAM和外设。
5.  验证非法地址和错误响应。
6.  检查CPU接口协议和复位启动行为。
7.  评估CPU/DMA共享内存的一致性要求。

### 交付物

-   CPU Integration RTL/Checklist。
-   必要的Bus Adapter。
-   Integration Tests。
-   Access Coverage。
-   集成验证报告。

### 验收标准

-   CPU释放复位后可发起正确总线事务。
-   CPU可访问ROM/SRAM/外设。
-   非法访问和错误响应符合规格。
-   接口行为与CPU IP文档一致。
-   不把从零验证CPU指令集作为本项目目标。

------------------------------------------------------------------------

## M10：Boot和Memory Subsystem

### 目标

完成SoC首次启动，实现从复位到执行Boot程序的系统闭环。

### 任务

1.  实现或集成Boot ROM。
2.  实现或集成SRAM Controller。
3.  建立SRAM Memory Model。
4.  确认Reset Vector和Boot流程。
5.  编写最小裸机Boot程序。
6.  验证SRAM初始化和读写。
7.  验证ROM写保护。
8.  验证CPU对外设的初始化访问。
9.  通过UART输出启动成功信息。

### 交付物

-   Boot ROM RTL。
-   SRAM Controller/Model。
-   Boot Firmware。
-   Boot/Memory Tests。
-   启动验证报告。

### 验收标准

完成如下启动闭环：

`Power On → POR → CPU Reset Release → Fetch Boot ROM → Execute Boot Code → Initialize SRAM/Peripheral → UART输出BOOT SUCCESS`

### 阶段Gate

SoC V1.0首次启动成功。

------------------------------------------------------------------------

## M11：CRG Clock/Reset

### 目标

完成时钟复位体系设计与验证。

### 任务

1.  定义Clock Source、Divider、Mux和Clock Gating行为。
2.  定义POR、Software Reset、Watchdog Reset和Peripheral Reset。
3.  实现或集成Reset Controller。
4.  验证异步断言、同步释放。
5.  验证多Clock Domain和局部复位。
6.  验证事务期间Reset行为。
7.  分析复位释放顺序和Reset Domain Crossing。
8.  持续运行CDC/RDC检查。

### 交付物

-   CRG RTL。
-   Clock/Reset Specification。
-   Register Specification/RAL。
-   Reset Verification Plan。
-   SVA。
-   CDC/RDC报告。

### 验收标准

-   时钟和复位顺序正确。
-   异步断言、同步释放符合设计要求。
-   局部复位不会破坏其他正常工作域。
-   Reset相关CDC/RDC告警完成分类和处理。

------------------------------------------------------------------------

## M12：Interrupt Controller/Watchdog

### 目标

完成中断控制和Watchdog系统级闭环。

### 任务

1.  定义Interrupt Source、Pending、Mask、Priority和Clear语义。
2.  实现或集成Interrupt Controller并接入CPU。
3.  验证Timer、DMA、UART等中断源。
4.  编写ISR软件测试。
5.  验证多中断同时到达。
6.  验证屏蔽、清除和优先级行为。
7.  验证Watchdog超时、中断和复位行为。
8.  检查Interrupt与Reset交互。

### 交付物

-   Interrupt Controller RTL/Specification。
-   Register Spec/RAL。
-   Reference Model。
-   Test Plan/Test Cases。
-   Watchdog RTL/Tests。
-   验证报告。

### 验收标准

-   Pending/Mask/Clear/Priority行为正确。
-   CPU可正确响应中断并执行ISR。
-   多中断场景符合优先级策略。
-   Watchdog中断和复位行为正确。

------------------------------------------------------------------------

## M13：UPF/Power Domain

### 目标

建立低功耗域架构和Power-aware验证流程。

### 任务

1.  提前确认商业工具的UPF和Power-aware仿真流程可用。
2.  定义Power Domain、Supply Net和Power State。
3.  定义Power Switch、Isolation和Retention策略。
4.  建立UPF文件并检查RTL一致性。
5.  运行Power-aware仿真。
6.  验证Power Down/Up。
7.  检查Isolation、Retention和X传播。
8.  验证Power状态与Reset交互。

### 交付物

-   Power Architecture。
-   UPF文件。
-   Power State Specification。
-   Power-aware Test Plan。
-   仿真报告。

### 验收标准

-   Power Domain和状态定义清晰。
-   Isolation/Retention行为正确。
-   X传播行为符合预期。
-   UPF与RTL层次/信号对应关系正确。
-   工具流程稳定可重复。

### 建议初始域划分

可先采用一个Always-On域和一个可关断域，例如PD_ALWAYS_ON、PD_CPU、PD_PERIPHERAL；SRAM是否独立供电或Retention应由架构需求决定。先闭环一个简单场景，再逐步增加复杂度。

------------------------------------------------------------------------

## M14：Sleep/Wakeup

### 目标

完成低功耗Sleep/Wakeup系统级验证。

### 任务

1.  定义Sleep状态机和进入条件。
2.  定义Wakeup Source及优先级/屏蔽策略。
3.  验证CPU Sleep。
4.  验证Timer和外部IRQ唤醒。
5.  验证Power Down/Up、Isolation和Retention恢复。
6.  验证DMA活动期间Sleep策略。
7.  验证并发Wakeup和Reset交互。
8.  验证CPU恢复执行和寄存器状态。

### 交付物

-   Low Power Controller RTL。
-   Sleep/Wakeup Specification。
-   Wakeup Sequence。
-   Power State Scoreboard。
-   Test Plan和Regression报告。

### 验收标准

完成如下低功耗闭环：

`CPU Running → Sleep Request → Low Power/Power Down → Wakeup → Power Up → Restore State → CPU Resume`

------------------------------------------------------------------------

## M15：MBIST集成与错误注入

### 目标

验证DFT集成边界及系统异常处理能力。

### 任务

1.  确认是否有实际MBIST IP/DFT工具可用。
2.  定义MBIST Controller与SRAM接口边界。
3.  定义Start/Busy/Done/Fail等状态和寄存器。
4.  验证MBIST期间总线访问限制。
5.  验证Reset交互和测试后恢复。
6.  建立非法地址、DMA错误和存储错误注入机制。
7.  验证错误状态、报告和恢复行为。

### 交付物

-   MBIST Integration Specification。
-   Test Plan/Test Cases。
-   Error Injection Framework。
-   验证报告。

### 验收标准

-   状态转换正确。
-   MBIST期间访问限制符合规格。
-   Reset和恢复行为正确。
-   错误能够被检测并报告。
-   若无真实MBIST
    IP，则使用抽象模型验证SoC集成边界，不把自研DFT算法作为必需任务。

------------------------------------------------------------------------

## M16：Coverage收敛

### 目标

完成需求、功能、协议和断言覆盖的收敛。

### 任务

1.  建立Requirement/Functional/Protocol/Assertion/Code/Cross
    Coverage映射。
2.  统计各模块及SoC级Coverage。
3.  分析未命中Coverpoint和Cross。
4.  补充定向测试。
5.  分析不可达项并审查Exclusion。
6.  形成Coverage Closure Report。

### 交付物

-   Coverage Plan/Model。
-   Coverage Report。
-   未命中分析记录。
-   Exclusion List。
-   Coverage Closure Report。

### 验收标准

-   关键需求均有验证证据。
-   未覆盖项有明确原因。
-   Exclusion经过审查并有依据。
-   不以单一Coverage百分比代替验证质量判断。

------------------------------------------------------------------------

## M17：Formal/CDC/RDC/Stress

### 目标

完成关键性质证明、跨时钟/复位检查和系统压力验证。

### 任务

1.  为仲裁、译码、FIFO、DMA、Interrupt和状态机建立Formal性质。
2.  审查Formal假设、约束和证明边界。
3.  运行CDC/RDC并检查同步器、多bit跨域和握手路径。
4.  检查复位释放和跨复位域路径。
5.  开展CPU+DMA、多Master和Backpressure压力测试。
6.  开展Reset+Bus、Interrupt+DMA、Sleep/Wakeup组合测试。
7.  修复严重问题并完成回归。
8.  整理未证明性质、CDC/RDC Waiver和风险项。

### 交付物

-   Formal Plan/Properties/Report。
-   CDC/RDC Report。
-   Stress Plan/Regression Report。
-   Bug Closure Report。

### 验收标准

-   关键Formal性质通过，或对未证明原因有明确解释。
-   CDC/RDC告警完成分类、整改或有依据的Waiver。
-   严重问题修复并通过回归。
-   Stress测试无未解释错误、数据损坏或死锁。

------------------------------------------------------------------------

## M18：Final Sign-off

### 目标

完成SoC V1.0验证签核和项目归档。

### 任务

1.  冻结RTL、Testbench、配置和工具版本。
2.  运行最终Regression并归档Seed/Log。
3.  审查Test Plan/Test Case完成情况。
4.  审查Coverage、Formal、CDC/RDC、Lint和UPF结果。
5.  审查Bug、Waiver和遗留问题。
6.  编写Final Verification Report。
7.  整理SoC架构图、验证环境图、关键Bug案例和项目展示材料。

### 交付物

-   SoC Architecture及接口文档。
-   RTL源码和版本记录。
-   UVM验证环境及测试用例。
-   Regression结果和Coverage报告。
-   Lint/CDC/RDC/Formal/UPF报告。
-   Bug/Waiver清单。
-   Final Verification Report。
-   项目展示材料。

### 验收标准

-   SoC可重复编译和运行。
-   Boot、CPU程序、DMA搬运、外设、中断、Reset和低功耗场景通过。
-   重要需求有可追溯验证证据。
-   无未解决的高严重度Bug。
-   所有遗留问题、限制和Waiver均有说明。
-   项目可由第三方根据文档复现主要验证流程。

### 阶段Gate

SoC V1.0正式完成。

------------------------------------------------------------------------

## 4. 每月执行节奏

建议每个月采用四周循环：

  ---------------------------------------------------------------------------------------------------------------
  周次                    主要工作                                        典型输出
  ----------------------- ----------------------------------------------- ---------------------------------------
  第1周                   技术调研、规格梳理、架构/设计评审               Spec更新、Review记录、风险清单

  第2周                   RTL/脚本实现或AI生成后人工Review                RTL/脚本、Review记录、Lint结果

  第3周                   UVM环境、Reference Model、测试、SVA开发         Test、Scoreboard、Assertion、Coverage

  第4周                   仿真Debug、Regression、Coverage分析和月度验收   Regression报告、Bug记录、月度总结
  ---------------------------------------------------------------------------------------------------------------

M1--M4阶段可将RTL实现工作替换为规范、寄存器生成和验证基础设施建设。

### 建议每周时间分配

若每周可投入约15小时，可参考：

-   RTL/脚本实现与审查：4小时。
-   UVM验证与测试开发：5小时。
-   工具运行、Debug和分析：2小时。
-   技术学习与规格阅读：2小时。
-   文档、项目管理和复盘：2小时。

实际时间可根据工作繁忙程度调整；若投入时间不足，应优先保证关键交付物和验收质量，不要为了赶进度牺牲验证闭环。

------------------------------------------------------------------------

## 5. 项目质量控制规则

1.  每个IP必须有Specification和Verification Plan。
2.  RTL提交必须运行Lint。
3.  关键接口必须有协议检查或SVA。
4.  CDC/RDC从架构阶段持续开展，不要等到项目末期才首次运行。
5.  Formal从小模块和关键性质逐步引入。
6.  每个阶段都要统计Coverage并分析未命中项。
7.  每个Bug必须记录ID、复现条件、根因、修复版本和回归结果。
8.  规格必须版本化，RTL和验证环境要能追溯到对应规格版本。
9.  关键修改必须运行相应Regression。
10. 所有Waiver必须说明理由、影响范围和审批/Review结论。
11. Reference Model应独立于RTL实现，避免同源错误。
12. AI生成的内容必须经过人工审查和工具验证，不能直接视为正确实现。

### 需求ID示例

-   `BUS-001`：AXI地址译码正确。
-   `BUS-002`：AXI仲裁满足公平性/优先级要求。
-   `RST-001`：POR复位行为正确。
-   `RST-002`：软件复位行为正确。
-   `DMA-001`：DMA数据搬运正确。
-   `INT-001`：Interrupt Pending行为正确。
-   `LP-001`：Power Down行为正确。

------------------------------------------------------------------------

## 6. 项目阶段Gate总表

  Gate     目标月份 通过条件
  ------ ---------- ----------------------------------------------
  G1             M2 寄存器规格、RTL/RAL生成和一致性检查闭环
  G2             M4 编译、仿真、Regression、Coverage和报告自动化
  G3             M6 SoC UVM环境骨架可运行
  G4             M8 总线互连/桥接验证达到阶段目标
  G5            M10 RISC-V CPU Boot成功
  G6            M12 Clock/Reset/Interrupt系统功能闭环
  G7            M14 Power/Sleep/Wakeup闭环
  G8            M15 MBIST集成边界或错误注入专题完成
  G9            M17 Formal、CDC/RDC和Stress风险收敛
  G10           M18 SoC V1.0 Final Sign-off

------------------------------------------------------------------------

## 7. 面试展示与项目表述建议

本项目应如实表述为**个人自主设计规划、AI辅助实现、本人负责规格审查和验证闭环的工程实践项目**，不要将其描述为原公司实际量产项目或虚构工作经历。

面试展示重点建议放在：

1.  SoC架构设计与IP集成决策。
2.  AXI Interconnect验证策略和关键Bug案例。
3.  CPU Boot和系统级验证闭环。
4.  UVM环境架构、Scoreboard和Reference Model。
5.  Coverage收敛方法。
6.  Formal、CDC/RDC和Sign-off经验。
7.  对DDR子系统的后续学习和扩展规划。

项目成果必须能够展示源码、规格、测试、日志、报告和问题闭环证据。面试时明确区分本人完成的工作、AI辅助生成的内容、复用的第三方IP和尚未实现的部分。

------------------------------------------------------------------------

## 8. 每月复盘模板

每个月结束时，填写以下内容：

``` text
月份：
本月目标：
本月完成任务：
未完成任务：
关键交付物及路径：
Regression结果：
Coverage结果：
新增Bug：
已关闭Bug：
Formal/CDC/RDC结果（如适用）：
本月遇到的主要问题：
问题根因及解决方案：
是否通过本月验收：
未通过项及延期原因：
下月计划调整：
```

**最终原则：**
以可复现的工程成果和验证证据衡量项目进度，而不是以写了多少RTL、跑了多少测试或计划表打了多少勾来衡量。
