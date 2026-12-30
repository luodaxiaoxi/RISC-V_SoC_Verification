# Verification Environment Specification

## 1. Overview

The environment is a UVM 1.2 testbench wrapping the minimal C910 SoC
(`04_RTL/soc_top/soc_top.v`). Because the minimal SoC only exposes clock/reset
at its top level, internal bus signals (CPU AXI BIU, APB bridge output, timer
IRQ) are probed with hierarchical assigns in `tb_top.sv` into SV interfaces.

```
+----------------------------------------------------------------------------------+
| tb_top.sv                                                                         |
|                                                                                   |
|  clk_rst_if ── clk/rst ──> soc_top (dut)                                          |
|  axi_if <── probes ── dut.biu_pad_* (CPU BIU AXI master)                          |
|  apb_if <── probes ── dut.psel_s2 / apb_xx_* / tim_apb_prdata                     |
|  irq_if <── probes ── dut.timer_irq / dut.xx_intc_vld / openC910 plic_core0_me_int|
|  status_if <── probes ── CPU WB data regs → pass_detect / fail_detect             |
|  SVA: axi_protocol_assertions / apb_protocol_assertions / reset_assertions /    |
|       soc_assertions                                                              |
|  firmware backdoor loader: inst.pat -> ROM model, data.pat -> SRAM model         |
+----------------------------------------------------------------------------------+
                │ uvm_config_db (clk_rst_vif, axi_vif, apb_vif, irq_vif, status_vif)
                ▼
+----------------------------------------------------------------------------------+
| UVM env (soc_env)                                                                 |
|  cfg: soc_env_cfg (vifs, active/passive, expectation flags, shared state)         |
|  agents: axi_agent(passive) / apb_agent(passive) / irq_agent(passive) /           |
|          reset_agent(active)                                                      |
|  scoreboard: soc_scoreboard (AXI/APB/IRQ analysis)                                |
|  coverage: soc_coverage_collector (axi_cov, apb_cov, cross_cov, soc_func_cov)     |
|  RAL: timer_reg_block + apb_reg_adapter + uvm_reg_predictor(passive)              |
|  reference model: soc_ref_model (SV shadow + DPI-C helpers)                       |
|  virtual sequencer: soc_virtual_sequencer (reset_sqr, cfg/state)                   |
+----------------------------------------------------------------------------------+
                ▲
                │
       soc_base_test ──> virtual sequences (soc_smoke_vseq, ...) ──> sequences
```

## 2. Component Specification

### 2.1 Interfaces (`01_UVM_Environment/common/soc_if.sv`)

| Interface | Clock/Reset | Signals | Used by |
|---|---|---|---|
| `clk_rst_if` | — | `clk`, `rst_n` | clock gen (tb), reset_driver |
| `axi_if` | `clk`, `rst_n` | AR/AW/W/B/R channels (40-bit addr, 128-bit data, 8-bit ID, 16-bit WSTRB) + `mon_cb` clocking block | axi_monitor, AXI SVA |
| `apb_if` | `clk`, `rst_n` | `psel/penable/pwrite/paddr[39:0]/pwdata[31:0]/prdata[31:0]` + `mon_cb` | apb_monitor, APB SVA |
| `irq_if` | `clk`, `rst_n` | `timer_irq[3:0]`, `xx_intc_vld[39:0]`, `plic_core0_me_int` + `mon_cb` | irq_monitor, IRQ SVA |
| `status_if` | `clk`, `rst_n` | `wb0/1/2[63:0]`, `pass_detect`, `fail_detect`, `cycle_count[31:0]` | base vseq, scoreboard |

### 2.2 Agents (`01_UVM_Environment/agent/`)

| Agent | Mode | Components | Analysis port | Notes |
|---|---|---|---|---|
| `axi_agent` | PASSIVE | `axi_monitor` | `ap : axi_item` | Assembles AR/R and AW/W/B into transactions; queues assume in-order responses (matches single-master minimal SoC) |
| `apb_agent` | PASSIVE | `apb_monitor` | `ap : apb_item` | Emits one item per SETUP→ACCESS pair |
| `irq_agent` | PASSIVE | `irq_monitor` | `ap : irq_item` | Emits per rising edge of timer_irq lines, changes of xx_intc_vld, rising plic me_int |
| `reset_agent` | ACTIVE | `reset_driver`, `uvm_sequencer#(reset_item)` | — | Drives `clk_rst_if.rst_n`: assert low, wait `hold_cycles`, release |

### 2.3 Environment Config (`soc_env_cfg`)

Fields:
- `clk_rst_vif`, `axi_vif`, `apb_vif`, `irq_vif`, `status_vif`
- active/passive enums (default PASSIVE for bus agents)
- feature flags `has_dma=0`, `has_power=0`
- per-test expectations: `expect_axi_activity`, `expect_sram_access`,
  `expect_apb_activity`, `expect_timer_ops`, `expect_timer_irq`,
  `expect_plic_irq`, `check_addr_ranges`, `check_timer_readback`
- `max_fw_cycles` (default 200000)
- `state : soc_shared_state` (counters/flags shared with sequence & coverage)

### 2.4 Scoreboard (`scoreboard/soc_scoreboard.svh`)

- `write_sb_axi`: region decode via DPI-C `soc_ref_model::addr_region`;
  counts reads/writes/SRAM/ROM/APB/err; flags error-region or unmapped access;
  checks OKAY response, legal burst, beat count == len+1.
- `write_sb_apb`: checks address in APB region; for timer window counts ops,
  updates reference model on writes, checks deterministic read-back (load/ctrl).
- `write_sb_irq`: counts timer_irq per channel, xx_intc_vld events, PLIC me events.
- `check_phase`: per-test expectation checks + summary log `[SB_SUMMARY]`.

### 2.5 Reference Model (`reference_model/`)

- `soc_ref_model.svh`:
  - static `addr_region()` → DPI-C `dpi_soc_addr_region()`
  - static `timer_plic_id()` → DPI-C `dpi_soc_plic_irq_id()`
  - timer shadow for load/ctrl registers; `write_apb()` / `read_apb()`
- `dpi/soc_dpi_model.c`: C implementation compiled into VCS via DPI-C.

### 2.6 RAL (`env/ral/`)

- `timer_reg_block`: 4 timer channels × 5 regs (0x14 stride) + global regs
  (0x9c? see RTL: summary 0xa0, clear-all 0xa4, raw 0xa8). Map base 0, absolute
  addresses = 0x10011000 + offset (matches APB monitor's full paddr).
- `apb_reg_adapter`: `bus2reg` fills kind/addr/data/status from `apb_item`.
- `uvm_reg_predictor #(apb_item)` connected to `apb_agt.mon.ap`; updates mirror
  passively (no active bus master). Verified: `t1_load` mirror = 0x12c after smoke.

### 2.7 Scoreboard / Coverage / Virtual Sequencer

- `soc_coverage_collector` classes: `axi_cov`, `apb_cov`, `cross_cov`, `soc_func_cov`.
- `soc_virtual_sequencer`: holds `cfg`, `reset_sqr`; extension points for
  future active `axi_sqr`/`apb_sqr`/`irq_sqr`.

### 2.8 Tests (`03_Testcase/`)

| Test class | Directory | Description |
|---|---|---|
| `soc_smoke_test` | `smoke_test/` | Reset + firmware PASS + basic activity |
| `soc_bus_test` | `bus_test/` | AXI + APB + timer register accesses |
| `soc_memory_test` | `memory_test/` | SRAM access via firmware + AXI check |
| `soc_interrupt_test` | `interrupt_test/` | Timer→PLIC→CPU IRQ path |
| `soc_reset_test` | `reset_test/` | Extended reset + quiet output + boot |
| `soc_dma_test` | `dma_test/` | Placeholder (no DMA) |
| `soc_power_test` | `power_test/` | Placeholder (no low power) |
| `soc_stress_test` | `stress_test/` | Placeholder extended smoke |

### 2.9 Assertions (`04_Assertion/`)

| File | Key checks |
|---|---|
| `axi_assertion/axi_protocol_assertions.sv` | AR/AW/W/B/R payload stability while valid&&!ready; known VALIDs |
| `apb_assertion/apb_protocol_assertions.sv` | SETUP→ACCESS; penable implies psel; addr/pwdata stable; known controls/data |
| `reset_assertion/reset_assertions.sv` | timer_irq/xx_intc_vld idle in reset; AXI known after release |
| `soc_assertion/soc_assertions.sv` | xx_intc_vld mapping == timer_irq; timer_irq[0] → PLIC me_int |

## 3. Build & Run

```bash
# 1) Firmware (once, or after editing sw/test_min.c)
make -C sw

# 2) Compile UVM env (VCS-MX O-2018.09-1)
./06_Tools_and_Scripts/compile/compile.sh           # COV=1 for code coverage

# 3) Run one test
./06_Tools_and_Scripts/simulation/run_test.sh soc_smoke_test 1

# 4) Regression
python3 06_Tools_and_Scripts/regression/regress.py --suite soc --seeds 1

# 5) Coverage report (urg)
./06_Tools_and_Scripts/coverage/gen_coverage_report.sh

# 6) Waveform
./06_Tools_and_Scripts/simulation/run_test.sh soc_smoke_test 1 1   # dump=1 -> wave.fsdb
verdi -dbdir 05_Verification/work/simv_uvm.daidir -ssf 05_Verification/work/wave.fsdb &
```

## 4. File Map (UVM env)

| Path | Contents |
|---|---|
| `01_UVM_Environment/common/` | `soc_defs.svh`, `soc_if.sv`, `soc_shared_state.svh`, `soc_uvm_pkg.sv` |
| `01_UVM_Environment/agent/` | `axi_agent/`, `apb_agent/`, `irq_agent/`, `reset_agent/` |
| `01_UVM_Environment/env/` | `soc_env_cfg.svh`, `soc_env.svh`, `soc_base_test.svh`, `ral/` |
| `01_UVM_Environment/scoreboard/` | `soc_scoreboard.svh` |
| `01_UVM_Environment/reference_model/` | `soc_ref_model.svh`, `dpi/soc_dpi_model.c` |
| `01_UVM_Environment/virtual_sequencer/` | `soc_virtual_sequencer.svh` |
| `01_UVM_Environment/tb/` | `tb_top.sv` |
| `02_Sequence/` | `soc_virtual_sequence/`, `bus_sequence/`, `memory_sequence/`, `interrupt_sequence/`, `dma_sequence/` |
| `03_Testcase/` | 8 test directories |
| `04_Assertion/` | 4 SVA directories |
| `05_Coverage/` | `functional_coverage/`, `protocol_coverage/`, `cross_coverage/`, `coverage_plan.md`, `coverage_report/` |

## 5. Extension Points

1. Add active AXI/APB agents (driver + sequencer) when external bus master
   ports are added to `soc_top`; hook them into `soc_virtual_sequencer`.
2. Replace backdoor firmware loading with host DMA / JTAG firmware download
   agent when available.
3. Replace SV timer shadow with a cycle-accurate reference model (SV or DPI-C)
   for timer counter/status/PLIC prediction.
4. Add DMA/power tests when `04_RTL/dma` / `04_RTL/low_power` are implemented;
   update `Verification_Plan` and `coverage_plan`.
