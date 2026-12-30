# Test Report Template

| Field | Value |
|---|---|
| Test name | `<UVM_TESTNAME>` |
| Test case ID | `<T-xx>` |
| Firmware image | `sw/build/inst.pat`, `sw/build/data.pat` |
| Seed | `<seed>` |
| Simulator | VCS-MX `<version>` |
| Date / Tester | `<date>` / `<name>` |
| Result | PASS / FAIL |

## 1. Test Objective

<What feature / verification item is being tested>

## 2. Configuration

| Item | Value |
|---|---|
| UVM test | `<class>` |
| Virtual sequence | `<class>` |
| Expectation flags | `expect_axi=.. expect_apb=.. expect_timer_irq=..` |
| Firmware | `<test_min.c / other>` |
| Coverage enabled | yes/no |

## 3. Execution Summary

| Metric | Value |
|---|---|
| UVM_INFO | |
| UVM_WARNING | |
| UVM_ERROR | |
| UVM_FATAL | |
| Simulation time | |
| Cycles | |

## 4. Scoreboard Summary

```
AXI: rd=... wr=... (rom_rd=... sram_rd=... sram_wr=... apb=... err=...)
APB: rd=... wr=... timer_ops=...
IRQ: timer0=... xintc=... plic_me=...
FW : done=... pass=...
```

## 5. Assertions & Coverage

- Assertion failures: `<none / list>`
- Functional coverage contribution: `<covergroups / score>`

## 6. Conclusion / Sign-off

- [ ] All checks passed
- [ ] Logs stored under `07_Regression_Result/...`
- [ ] No open bug or waiver required
