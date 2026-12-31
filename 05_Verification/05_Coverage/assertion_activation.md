# SVA Activation Evidence (EV-11 / REQ-COV-004)

Generated: 2026-12-31T06:05:55Z

- DUT/non-alt assertions tracked: **58**
- Alt selftest-only assertions (protocol selftest scope, excluded from DUT coverage): **18**
- Active (real_successes > 0, failures = 0): **44**
- Vacuous/uncovered (real_successes = 0): **14**
- Failed: **0**
- Without attempts: **0**

> Zero failures is not activation evidence; attempts and real successes are parsed from urg `asserts.txt`.

| Assertion | Attempts | Real Successes | Failures | Incomplete | Status |
|---|---:|---:|---:|---:|---|
| `tb_top.u_apb_sva.a_access_one_cycle` | 117261 | 382 | 0 | 0 | ACTIVE |
| `tb_top.u_apb_sva.a_addr_stable` | 117261 | 382 | 0 | 0 | ACTIVE |
| `tb_top.u_apb_sva.a_ctrl_known` | 117261 | 765 | 0 | 0 | ACTIVE |
| `tb_top.u_apb_sva.a_rdata_known` | 117261 | 213 | 0 | 0 | ACTIVE |
| `tb_top.u_apb_sva.a_setup_to_access` | 117261 | 382 | 0 | 0 | ACTIVE |
| `tb_top.u_apb_sva.a_wdata_known` | 117261 | 169 | 0 | 0 | ACTIVE |
| `tb_top.u_apb_sva.a_wdata_stable` | 117261 | 169 | 0 | 0 | ACTIVE |
| `tb_top.u_axi_sva.a_ar_known` | 117261 | 950 | 0 | 0 | ACTIVE |
| `tb_top.u_axi_sva.a_ar_stable` | 117261 | 0 | 0 | 0 | VACUOUS |
| `tb_top.u_axi_sva.a_aw_known` | 117261 | 234 | 0 | 0 | ACTIVE |
| `tb_top.u_axi_sva.a_aw_stable` | 117261 | 11 | 0 | 0 | ACTIVE |
| `tb_top.u_axi_sva.a_b_known` | 117261 | 223 | 0 | 0 | ACTIVE |
| `tb_top.u_axi_sva.a_b_stable` | 117261 | 0 | 0 | 0 | VACUOUS |
| `tb_top.u_axi_sva.a_ctrl_known` | 117261 | 116022 | 0 | 0 | ACTIVE |
| `tb_top.u_axi_sva.a_r_known` | 117261 | 1981 | 0 | 0 | ACTIVE |
| `tb_top.u_axi_sva.a_r_stable` | 117261 | 0 | 0 | 0 | VACUOUS |
| `tb_top.u_axi_sva.a_w_known` | 117261 | 223 | 0 | 0 | ACTIVE |
| `tb_top.u_axi_sva.a_w_stable` | 117261 | 0 | 0 | 0 | VACUOUS |
| `tb_top.u_ip_apb_sva.a_access_one_cycle` | 117261 | 164 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_apb_sva.a_addr_stable` | 117261 | 164 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_apb_sva.a_ctrl_known` | 117261 | 328 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_apb_sva.a_rdata_known` | 117261 | 104 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_apb_sva.a_setup_to_access` | 117261 | 164 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_apb_sva.a_wdata_known` | 117261 | 60 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_apb_sva.a_wdata_stable` | 117261 | 60 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_axi_sva.a_ar_known` | 117261 | 11 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_axi_sva.a_ar_stable` | 117261 | 0 | 0 | 0 | VACUOUS |
| `tb_top.u_ip_axi_sva.a_aw_known` | 117261 | 13 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_axi_sva.a_aw_stable` | 117261 | 0 | 0 | 0 | VACUOUS |
| `tb_top.u_ip_axi_sva.a_b_known` | 117261 | 13 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_axi_sva.a_b_stable` | 117261 | 0 | 0 | 0 | VACUOUS |
| `tb_top.u_ip_axi_sva.a_ctrl_known` | 117261 | 998 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_axi_sva.a_r_known` | 117261 | 12 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_axi_sva.a_r_stable` | 117261 | 0 | 0 | 0 | VACUOUS |
| `tb_top.u_ip_axi_sva.a_w_known` | 117261 | 14 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_axi_sva.a_w_stable` | 117261 | 0 | 0 | 0 | VACUOUS |
| `tb_top.u_ip_bridge_apb_sva.a_access_one_cycle` | 117261 | 4 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_bridge_apb_sva.a_addr_stable` | 117261 | 4 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_bridge_apb_sva.a_ctrl_known` | 117261 | 8 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_bridge_apb_sva.a_rdata_known` | 117261 | 2 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_bridge_apb_sva.a_setup_to_access` | 117261 | 4 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_bridge_apb_sva.a_wdata_known` | 117261 | 2 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_bridge_apb_sva.a_wdata_stable` | 117261 | 2 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_rom_axi_sva.a_ar_known` | 117261 | 2 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_rom_axi_sva.a_ar_stable` | 117261 | 0 | 0 | 0 | VACUOUS |
| `tb_top.u_ip_rom_axi_sva.a_aw_known` | 117261 | 1 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_rom_axi_sva.a_aw_stable` | 117261 | 0 | 0 | 0 | VACUOUS |
| `tb_top.u_ip_rom_axi_sva.a_b_known` | 117261 | 1 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_rom_axi_sva.a_b_stable` | 117261 | 0 | 0 | 0 | VACUOUS |
| `tb_top.u_ip_rom_axi_sva.a_ctrl_known` | 117261 | 998 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_rom_axi_sva.a_r_known` | 117261 | 2 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_rom_axi_sva.a_r_stable` | 117261 | 0 | 0 | 0 | VACUOUS |
| `tb_top.u_ip_rom_axi_sva.a_w_known` | 117261 | 1 | 0 | 0 | ACTIVE |
| `tb_top.u_ip_rom_axi_sva.a_w_stable` | 117261 | 0 | 0 | 0 | VACUOUS |
| `tb_top.u_rst_sva.a_rst_release_known` | 117261 | 11 | 0 | 0 | ACTIVE |
| `tb_top.u_rst_sva.a_rst_timer_idle` | 117261 | 1224 | 0 | 4 | ACTIVE |
| `tb_top.u_rst_sva.a_rst_xintc_idle` | 117261 | 1224 | 0 | 4 | ACTIVE |
| `tb_top.u_soc_sva.a_xintc_map` | 117261 | 116022 | 0 | 0 | ACTIVE |

## Vacuous/uncovered SVA to track

- `tb_top.u_axi_sva.a_ar_stable`: attempts=117261 real_successes=0 (reason/closure tracked in coverage closure plan)
- `tb_top.u_axi_sva.a_b_stable`: attempts=117261 real_successes=0 (reason/closure tracked in coverage closure plan)
- `tb_top.u_axi_sva.a_r_stable`: attempts=117261 real_successes=0 (reason/closure tracked in coverage closure plan)
- `tb_top.u_axi_sva.a_w_stable`: attempts=117261 real_successes=0 (reason/closure tracked in coverage closure plan)
- `tb_top.u_ip_axi_sva.a_ar_stable`: attempts=117261 real_successes=0 (reason/closure tracked in coverage closure plan)
- `tb_top.u_ip_axi_sva.a_aw_stable`: attempts=117261 real_successes=0 (reason/closure tracked in coverage closure plan)
- `tb_top.u_ip_axi_sva.a_b_stable`: attempts=117261 real_successes=0 (reason/closure tracked in coverage closure plan)
- `tb_top.u_ip_axi_sva.a_r_stable`: attempts=117261 real_successes=0 (reason/closure tracked in coverage closure plan)
- `tb_top.u_ip_axi_sva.a_w_stable`: attempts=117261 real_successes=0 (reason/closure tracked in coverage closure plan)
- `tb_top.u_ip_rom_axi_sva.a_ar_stable`: attempts=117261 real_successes=0 (reason/closure tracked in coverage closure plan)
- `tb_top.u_ip_rom_axi_sva.a_aw_stable`: attempts=117261 real_successes=0 (reason/closure tracked in coverage closure plan)
- `tb_top.u_ip_rom_axi_sva.a_b_stable`: attempts=117261 real_successes=0 (reason/closure tracked in coverage closure plan)
- `tb_top.u_ip_rom_axi_sva.a_r_stable`: attempts=117261 real_successes=0 (reason/closure tracked in coverage closure plan)
- `tb_top.u_ip_rom_axi_sva.a_w_stable`: attempts=117261 real_successes=0 (reason/closure tracked in coverage closure plan)
