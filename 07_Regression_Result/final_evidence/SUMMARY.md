# Final Evidence Package (EV-11/EV-12/EV-14)

Committed copy of actual run artifacts from the final COV=1 baseline on 2026-12-31
(build_id `9a22bf68d908a2adf5bc3e29b6b3f2946d8428cc4737e2fae0760aae3fe9fb29`,
VCS-MX O-2018.09-1, firmware id `4448f27e2dd979af022ce755ca42cf94dd9d38d3ab6e9afff31af3fb9048e0ac`).

| Suite | Result | Evidence |
|---|---|---|
| tooling_selftest | 27/27 fixtures PASS | `tooling_selftest_result.json` |
| env_selftest | 7/7 PASS | `runs/soc_*_seed1_*/result.json` + `.log` |
| ip_directed | 4/4 PASS | `runs/soc_*_bench_test_seed1_*/` |
| soc_smoke | 1/1 PASS | `runs/soc_smoke_test_seed1_*/` |
| soc_directed | 6/6 PASS | bus/memory/interrupt/plic_sources/reset/error_response runs |
| nightly_random | 3/3 PASS (seeds 1,2,3) | `runs/soc_stress_test_seed{1,2,3}_*/` |
| coverage merge | 14 eligible runs selected, 7 env_selftest excluded | `05_Verification/05_Coverage/coverage_merge_manifest.json`; GROUP 94.05%, ASSERT 59.21% |
| SVA activation | DUT 58 = 44 active + 14 vacuous + 0 failed + 0 no-attempt | `05_Verification/05_Coverage/assertion_activation.{md,json}` |

`runs/<run_id>/result.json` contains exact command, git commit+dirty, tool/build/firmware
identity, timing, simulator exit code, UVM counts, firmware status, checker/pending flags,
log hash/path and per-run coverage snapshot path. Log files are copied alongside.
The source working-directory coverage snapshots remain under
`05_Verification/work/runs/<run_id>/coverage_testdata/` (ignored generated artifacts);
their hashes and run IDs are recorded in `coverage_merge_manifest.json`.

Historical 8-test (`935d449`) results remain under `07_Regression_Result/soc_regression/`
and `05_Verification/07_Test_Report/` with historical notes; they are not current acceptance.
