> **历史报告说明（2026-12-31）**：本报告记录 Issue #2 review commit `935d449` / Issue #1 修复前
> 的 8-test single-seed bring-up 基线（scope=8 runner tests incl. 3 placeholders）
> （旧 WB magic 完成检测 / 旧覆盖率 63.64%）。EV-06..EV-14 完成后当前流程已改为 PS3 mailbox
> 完成协议、字节内存模型、Timer oracle/精确 RAL、PLIC 配置感知检查、bridge checker 与
> 需求驱动 coverage/SVA evidence；当前基线为 tooling_selftest 1/1、env_selftest 7/7、
> ip_directed 4/4、soc_smoke 1/1、soc_directed 6/6、nightly_random 3/3，GROUP 94.05%、
> ASSERT 59.21%（详见根目录 README 与 `08_Analysis_and_Signoff/09_Final_Verification_Report/`）。

# Smoke Test Report — soc_smoke_test

| Field | Value |
|---|---|
| Test name | `soc_smoke_test` |
| Test case ID | T-00 |
| Firmware image | `sw/build/inst.pat`, `sw/build/data.pat` (`sw/test_min.c`) |
| Seed | 1 |
| Simulator | Synopsys VCS-MX O-2018.09-1 (Full64) |
| UVM | 1.2 (`-ntb_opts uvm-1.2`) |
| Date | 2026-12-30 |
| Result | **PASS** |

## 1. Test Objective

Verify end-to-end SoC boot and basic activity:
1. Reset sequence from UVM reset agent (20 cycles hold), CPU boots from ROM at 0x0.
2. Firmware (test_min.c) executes SRAM read/write check, APB timer polling and
   timer→PLIC→CPU interrupt check.
3. UVM monitors observe AXI, APB and IRQ activity; scoreboard checks address
   legality and expectations; SVA protocol assertions active.

## 2. Configuration

| Item | Value |
|---|---|
| UVM test | `soc_smoke_test` |
| Virtual sequence | `soc_smoke_vseq` |
| Expectation flags | `expect_axi_activity=1`, `check_addr_ranges=1` |
| Clock | 10 ns (100 MHz), reset hold 20 cycles |
| Reference model | `soc_ref_model` + DPI-C `soc_dpi_model.c` |
| RAL | `timer_reg_block` passive predictor on APB monitor |

## 3. Execution Summary

| Metric | Value |
|---|---|
| UVM_INFO | 10 |
| UVM_WARNING | 0 |
| UVM_ERROR | 0 |
| UVM_FATAL | 0 |
| Simulation time | 526,950,000 ps (~52.7 us) |
| Firmware cycles | 5,235 |
| CPU time | ~1.4 s |

## 4. Scoreboard Summary

```
AXI: rd=63 wr=8 (rom_rd=50 sram_rd=3 sram_wr=0 apb=18 err=0)
APB: rd=10 wr=8 timer_ops=18 (timer_rd=10 timer_wr=8)
IRQ: timer0=1 xintc=1 plic_me=1
FW : done=1 pass=1
```

Notes:
- `sram_wr=0` because C910 L1/L2 are write-back; the firmware store remains in
  cache at end of test. SRAM activity is visible as cache-line fills (3 reads).
- `AXI apb=18` equals `APB timer_ops=18`: CPU timer register accesses cross
  AXI→AHB→APB and are captured by both monitors.

## 5. RAL Mirror

```
[RAL] Timer RAL mirror: t1_load=0x0000012c t1_ctrl=0x00000000 t1_status=0x00000000
```

`t1_load=0x12c` (300) matches the last firmware write to `TIMER1_LOAD`
(part 3 interrupt test), confirming the passive RAL predictor tracks APB traffic.

## 6. Assertions

All SVA checks green (0 failures):
- AXI: AR/AW/W/B/R payload stability, known VALID, no X
- APB: SETUP→ACCESS, penable/psel, payload stability, known control/data
- Reset: IRQ idle during reset, AXI known after release
- SoC: `xx_intc_vld[5:2] == timer_irq`, `timer_irq[0]` → PLIC me_int

## 7. Coverage

- Functional coverage contribution (merged with other 7 tests): 63.64%
  (see `05_Coverage/coverage_report/dashboard.html`).
- Smoke-only coverage report was also checked (63.64% with single test).

## 8. Conclusion

**PASS** — minimal C910 SoC boots, executes firmware, accesses ROM/SRAM/APB
timer via AXI/AHB/APB, raises timer interrupt through PLIC, and all UVM checks
and assertions pass without error.
