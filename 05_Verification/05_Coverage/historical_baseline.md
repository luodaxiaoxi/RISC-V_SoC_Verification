# Historical Baseline Metadata (do not use as current acceptance)

| Item | Value |
|---|---|
| Baseline label | Issue #2 review / pre-EV-06 bring-up baseline |
| Commit reference | `935d44940daee62cdd721ca6609be9d602b62ec7` (review commit; Issue #1 result fix followed in `3f02c34`) |
| Scope | 8 test suite (5 functional + 3 placeholder DMA/power/stress), single seed=1 |
| Functional group score at that time | 63.64% |
| Reports retained | `05_Verification/07_Test_Report/Regression_Report_soc.md`, `Smoke_Test_Report.md` |
| Why not current | Predates EV-06 mailbox completion, EV-07 memory model/uncached SRAM, EV-08 RAL/oracle, EV-09 PLIC/bridge checkers, EV-11 coverage model, EV-12/13/14 closure |
| Current replacement evidence | `coverage_merge_manifest.json` (14 merged runs, GROUP 94.05%, ASSERT 59.21%), `assertion_activation.md`, `requirements_traceability.md`, `08_Analysis_and_Signoff/09_Final_Verification_Report/Final_Verification_Report.md` |

Historical reports keep their commit/scope/run context; they must not be reused as
evidence for a later build/version without re-running and regenerating evidence.
