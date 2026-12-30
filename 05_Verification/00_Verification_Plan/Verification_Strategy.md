# Verification Strategy — Minimal C910 SoC

## 1. Goals

1. Verify the minimal SoC integration end-to-end with an industry-standard
   UVM 1.2 environment (agents, scoreboard, RAL, SVA, coverage, regression).
2. Combine two stimulus sources used in real SoC verification:
   - **C firmware** running on the C910 core (software-driven stimulus, self-checks)
   - **UVM virtual sequences** (reset control, expectation checks, synchronization)
3. Establish a reusable, extensible verification skeleton for future features
   (DMA, low power, more peripherals).

## 2. Methodology Overview

| Area | Approach |
|---|---|
| Testbench framework | UVM 1.2 on VCS-MX O-2018.09-1 (`-ntb_opts uvm-1.2`) |
| DUT integration | `tb_top.sv` instantiates `soc_top`; internal buses probed by hierarchical assigns into SV interfaces |
| Bus agents | Passive AXI monitor (CPU BIU), passive APB monitor (bridge→timer), passive IRQ monitor |
| Reset agent | Active reset driver + sequencer (`clk_rst_if`) |
| Stimulus generation | C firmware images (`inst.pat` / `data.pat`) loaded by backdoor into ROM/SRAM at t=0; virtual sequences control reset and checks |
| Checking | UVM scoreboard (address legality, APB read-back, IRQ/activity counts) + SVA assertions + firmware self-check (PASS/FAIL magic) |
| Reference model | SV timer shadow model + DPI-C helper functions (address region decode, PLIC IRQ ID mapping) |
| Register model | UVM RAL (`timer_reg_block`) with passive `uvm_reg_predictor` driven by APB monitor |
| Coverage | Covergroups: AXI protocol, APB protocol, bus/region cross, functional scenario + SVA |
| Regression | Python regression runner (`06_Tools_and_Scripts/regression/regress.py`) + log parser + urg coverage |
| Signoff | Coverage closure + bug closure + waiver tracking templates in `08_Analysis_and_Signoff/` |

## 3. Verification Levels

| Level | Description | In this project |
|---|---|---|
| L0 Block/Unit | Timer, bridges | Covered indirectly via APB/AXI monitors and SVA; unit-level testbenches can be added later |
| L1 Subsystem | `cpu_sub_system_axi` + interconnect + memory + timer | Covered by firmware-driven UVM tests |
| L2 SoC | `soc_top` full integration | Covered by all 8 UVM tests |
| L3 System | multi-SoC / UPF | Out of scope |

## 4. Stimulus Strategy

### 4.1 C firmware (software-driven stimulus)
- Firmware is compiled by `sw/Makefile` into:
  - `inst.pat` (`.text`/`.rodata`, linked at ROM 0x0)
  - `data.pat` (`.data`/`.bss`, linked at SRAM 0x40000)
- `tb_top.sv` loads both images via backdoor at time 0.
- `sw/test_min.c` performs:
  1. SRAM write/read patterns
  2. APB timer polling (load/ctrl/current/raw status/clear)
  3. Timer interrupt → PLIC source 18 → machine external interrupt handler (ID check)
  4. Normal return → crt0 `__exit` writes `0x444333222` to WB data → UVM detects PASS
     (failure jumps to `__fail` → `0x2382348720`).

### 4.2 UVM virtual sequences
- `soc_base_vseq`: reset, wait firmware done (via `status_if`), wait cycles
- `soc_smoke_vseq`: reset → wait firmware PASS
- `soc_reset_vseq`: extended reset hold + quiet output check + boot
- `soc_interrupt_vseq`: reset → wait PASS → assert IRQ counters non-zero
- `sram_check_vseq`: wait PASS → assert AXI SRAM traffic observed
- `timer_irq_wait_seq`: reusable wait until N timer IRQs observed
- Template active sequences: `apb_timer_cfg_seq`, `sram_rw_axi_seq`, `dma_transfer_seq`
  (compile-ready, used when active agents are added)

## 5. Checking Strategy

1. **Firmware self-check (end-to-end result)**
   - C910 writeback data snooped by `tb_top` into `status_if`; virtual sequence waits
     for `pass_detect`/`fail_detect`.
   - Timeout handled by `max_fw_cycles` (200k default).
2. **Protocol assertions (SVA)**
   - AXI: valid/payload stability while waiting for ready, known VALID signals
   - APB: setup→access, penable implies psel, address/data stability, known data
   - Reset: IRQ idle while reset asserted, AXI known after release
   - SoC: `xx_intc_vld[5:2] == timer_irq`, `timer_irq[0]` eventually reaches PLIC me_int
3. **Scoreboard checks**
   - Every AXI transaction region-classified (DPI-C) and checked against address map
   - No access to ERR region / unmapped addresses in normal tests
   - AXI response OKAY, legal burst type, beat count == len+1
   - APB accesses must target timer window; timer load/ctrl read-back compared with
     reference model shadow
   - Per-test expected activity flags: AXI, APB, timer ops, SRAM access, timer IRQ,
     PLIC IRQ
4. **RAL prediction**
   - Passive predictor updates `timer_reg_block` mirrors from observed APB writes;
     reported in `[RAL]` log line at end of test (e.g. `t1_load=0x12c`).
5. **DPI-C reference model**
   - `dpi_soc_addr_region()` and `dpi_soc_plic_irq_id()` from C library
     `reference_model/dpi/soc_dpi_model.c`.

## 6. Coverage Strategy

- Code/functional coverage goals: see `05_Coverage/coverage_plan.md`.
- Current implementation: SystemVerilog covergroups sampled by
  `soc_coverage_collector` (functional-only by default). Optional VCS code coverage
  via `COV=1 compile.sh` (`-cm line+cond+fsm+tgl+branch`).
- Coverage reports generated by urg into `05_Coverage/coverage_report/`.
- Coverage closure: uncovered bins tracked in `08_Analysis_and_Signoff/05_Coverage_Closure/`.

## 7. Regression Strategy

- Test list per suite (`smoke`, `module`, `soc`, `stress`) defined in `regress.py`.
- Seeds passed via `--seeds`; each run uses `-cm_name <test>_seed<seed>` so
  functional coverage accumulates per test in `simv_uvm.vdb`.
- Logs copied to `07_Regression_Result/<suite>/`; summary written to
  `07_Regression_Result/regression_summary/`.
- Gate criteria for regression PASS: `UVM_ERROR == 0`, `UVM_FATAL == 0`,
  firmware PASS magic observed, all SVA green.

## 8. Signoff Criteria (for this phase)

| Criterion | Target | Current |
|---|---|---|
| Directed tests pass | 8/8 (including placeholders) | 8/8 PASS |
| SVA failures | 0 | 0 |
| UVM_ERROR/FATAL | 0 | 0 |
| Functional coverage | Tracked, closure plan exists | 63.64% (single seed) |
| Test plan coverage | All implemented items mapped | Done |
| Bug closure | All found bugs fixed/waived | 1 issue fixed (arready probe) |
