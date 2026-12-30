# Coverage Closure Summary

## Current Status (2026-12-30)

| Metric | Value |
|---|---|
| Tests merged | 8 (`simv_uvm.vdb`, `-cm_name <test>_seed1`) |
| Functional coverage score | 63.64% |
| Report | `05_Verification/05_Coverage/coverage_report/dashboard.html` |
| Code coverage | Optional (`COV=1`), not yet collected |

## Open Coverage Holes & Closure Plan

| Hole | Closure action | Owner/Phase |
|---|---|---|
| AXI ERR region access | Add negative-test firmware writing/reading 0x2000_0000 | Phase 2 |
| AXI fixed/wrap burst | Add firmware/active master producing wrap/fixed transfers | Phase 2 |
| Long bursts (len 16-255) | Long cache-line / active master traffic | Phase 2 |
| APB timer2..4 registers | Extend firmware to exercise 4 channels | Phase 2 |
| APB read on clear/raw regs | Extend firmware to read all timer registers | Phase 2 |
| Assertion coverage | Enable `-cm assert` and review attempt/success | Phase 2 |

## Closure Criteria (proposed)

- All functional covergroup bins covered or waived with justification.
- 100% of planned tests implemented and passing.
- Assertion coverage: every assertion has at least one success.
