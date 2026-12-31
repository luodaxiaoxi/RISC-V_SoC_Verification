# Waiver List (EV-14)

Waiver rules:
- Every waiver must reference an actual requirement ID and/or coverage bin/assertion name.
- Record technical justification, owner, baseline version/commit, review status and expiry/invalidation condition.
- A missing stimulus or functional bug may not be waived by weakening a checker or deleting valid bins.
- Waivers with status OPEN/REVOKED are not covered evidence.

| ID | Requirement / Item | Type | Reason / Scope | Technical justification | Owner | Baseline / Version | Review status | Approved by / Date | Expiry / Invalidation condition |
|---|---|---|---|---|---|---|---|---|---|
| W-101 | DMA / low-power / UPF functional items (REQ scope 1.2; `soc_dma_test`, `soc_power_test`, low-power bins) | Scope out-of-scope | No DMA RTL and no low-power RTL/UPF in minimal C910 SoC | `04_RTL/dma/` and `04_RTL/low_power/` are empty placeholders; manifest marks tests `NOT_IMPLEMENTED`; low-power bins are excluded from closure in `coverage_closure_summary.md` | verification lead | minimal C910 baseline (HEAD `2026-12-31`) | Reviewed (scope) | verification lead / 2026-12-31 | Auto-invalid when DMA/low-power RTL or UPF support is integrated; tests must become implemented and pass |
| W-102 | VCS UPF power-aware simulation | Environment limitation (not functional waiver) | VCS-MX O-2018.09-1 lacks the required power-aware simulation flow (needs VCS 2020.12+) | No UPF flow in this environment; reported as NOT_RUN/BLOCKED, not as functional low-power pass | verification lead | VCS-MX O-2018.09-1 | Reviewed (tool limitation) | verification lead / 2026-12-31 | Invalid when environment provides VCS with UPF/NLP support; re-run low-power tests |
| W-103 | AXI response coverage bins `cp_resp.exokay`, `cp_resp.decerr` (`axi_cov.svh`) | Coverage scope limitation | Current DUT response sources never produce EXOKAY or DECERR | `axi_err128` returns SLVERR (`2'b10`) by design and legal slaves return OKAY; bins are retained (not deleted) to avoid hiding the contract; expected-response policy is checked separately | verification lead | minimal C910 baseline (`2026-12-31`), `axi_err128.v` | Reviewed (open tracking) | verification lead / 2026-12-31 | Invalid if interconnect/error slave response policy changes or exclusive/DECERR slaves are added; must hit bins or re-scope checker |
| W-002 | Old waiver for `sram_wr=0` / cache-hit SRAM self-check (REQ-MEM-002/003/004) | **REVOKED** | Previously claimed cache-hit firmware self-check covered SRAM correctness | Not acceptable as SRAM write-path proof: issue #2 EV-07 requires non-cacheable/fence writes visible on AXI and independent byte model check. Closed by firmware scenario 1 (D-cache disabled around SRAM R/W) + `soc_memory_model` + `soc_memory_selftest` faults | verification lead | revoked 2026-12-31 (baseline commit prior to EV-07) | REVOKED — not valid | verification lead / 2026-12-31 | N/A (closed by implementation); re-open only if uncached path regresses |

Notes:
- Coverage holes that still have no valid waiver/closure implementation (e.g., DUT AXI stall SVA
  activation, FIXED/WRAP/long-burst bins, SRAM large-window alias semantics) are tracked as open
  items in `05_Coverage_Closure/coverage_closure_summary.md` and `07_Bug_Closure/ip_cases.md`,
  not silently waived.
