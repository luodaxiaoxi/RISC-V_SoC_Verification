# Waiver List

| ID | Item (assertion/coverage/lint) | Reason | Justification | Approved by | Date |
|---|---|---|---|---|---|
| W-001 | Functional coverage bins requiring DMA / low power | RTL features not present in minimal SoC | Out of Phase-1 scope; tracked in coverage closure plan | verification lead | 2026-12-30 |
| W-002 | `sram_wr` AXI count expected 0 with write-back cache | C910 cache behavior is expected | Firmware self-check covers SRAM correctness | verification lead | 2026-12-30 |

Note: VCS 2018.09 on this machine cannot run UPF power-aware simulation
(requires VCS 2020.12+); documented as environment limitation, not a waiver
of functional low-power requirement.
