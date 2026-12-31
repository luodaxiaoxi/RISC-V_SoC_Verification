# Tools and Scripts

This directory contains the build, simulation, regression, coverage and
environment-check entry points for the minimal C910 SoC verification project.

## Supported platform and licensed tool versions

| Item | Supported / used version | Notes |
|---|---|---|
| OS | Linux x86_64 (currently CentOS 7, kernel 3.10) | Scripts assume bash 4.2+, GNU make 4.2+, Python >= 3.6 |
| Simulator | Synopsys VCS-MX **O-2018.09-1** (`$VCS_HOME/bin/vcs`) | UVM 1.2 via `-ntb_opts uvm-1.2`; DPI-C with system gcc/g++ 4.8.5 |
| Coverage | VCS `urg` under `$VCS_HOME/bin/urg` | Functional coverage reports; code coverage via `COV=1` |
| Firmware compiler | Nuclei RISC-V GCC 9.2.0 wrapper at `$TOOL_EXTENSION/riscv64-unknown-elf-gcc` | Wrapper handles T-Head `-march`/CSR/`sync` differences; see `~/c910_toolchain` |
| Waveform | Verdi O-2018.09-SP2 (optional) | `+DUMP` writes `wave.fsdb` |

Simulator/tool license settings are site-specific. Do **not** store license
files, license server credentials or tokens in this repository.

## Local environment configuration

Copy the example and edit paths for your site:

```bash
cp 06_Tools_and_Scripts/config/env.example.sh 06_Tools_and_Scripts/config/env.sh
# edit env.sh only locally (config/env.sh is ignored by git)
source 06_Tools_and_Scripts/config/env.sh
./06_Tools_and_Scripts/check_env.sh
```

`check_env.sh` checks Python/make/flock, VCS executable and version query, urg,
license environment variable presence (value is not printed), the RISC-V GCC
wrapper, `tools/Srec2vmem`, project filelists and write permission. It exits
non-zero if a required tool is missing.

## Reliable build flow (EV-02)

### Firmware (`sw/Makefile`)

`make -C sw` produces and validates one group:

- `sw/build/test_min.elf`
- `sw/build/inst.pat`
- `sw/build/data.pat`
- `sw/build/firmware_manifest.json`

The manifest records source hashes, compiler version, compile/link flags and
output hashes (`firmware_id`). Deleting any output (including `data.pat`)
triggers full regeneration; failures remove outputs instead of leaving stale
files or a `touch` placeholder.

### UVM build (`compile/compile.sh`)

```bash
./06_Tools_and_Scripts/compile/compile.sh          # ensure (default)
./06_Tools_and_Scripts/compile/compile.sh force    # force recompile
./06_Tools_and_Scripts/compile/compile.sh clean    # wipe work and recompile
./06_Tools_and_Scripts/compile/compile.sh check    # exit 0 only if fresh
```

`ensure` first ensures/checks firmware, then compares the current inputs
against `05_Verification/work/build_manifest.json`:

- RTL/UVM/header files from the nested filelists (`soc_uvm.f` -> `soc_min.fl` ->
  `c910_rtl.fl`) and include directories
- macros and compile/coverage options
- VCS version/build date
- firmware manifest identity

If fresh, compilation is skipped. If stale/missing, `simv_uvm` and the old
manifest are removed before compiling; a failed compile leaves no reusable
`simv_uvm`/manifest. `COV=1` builds a code-coverage binary and is preserved in
ensure/check mode when `COV` is not explicitly set.

### Minimal simulation (`sim/Makefile`)

`make -C sim run` uses the same manifest helper for `simv_min` (RTL filelist +
`tb_min.v` + VCS options + firmware identity). It removes old
`run_case.report`/`run.log` before running, checks the simulator exit code and
requires `run_case.report` to be `TEST PASS`.

## Test execution and results

```bash
./06_Tools_and_Scripts/simulation/run_test.sh <UVM_TESTNAME> [seed] [dump]
```

- Default `ENSURE_BUILD=1` runs `compile.sh` ensure before each test (including
  firmware freshness); set `ENSURE_BUILD=0` only when intentionally reusing a
  prepared build.
- Each run has a unique `run_id` and workspace:
  `05_Verification/work/runs/<run_id>/` containing the log and `result.json`.
- `result.json` records run_id, test, seed, exact command, simulator exit code,
  parsed final UVM counts, PASS/FAIL reasons, completion/checker flags
  (`checks`: UVM summary, Test Completion markers, scoreboard summary, fatal/
  timeout, firmware status, pending AXI/APB transactions), build_id,
  firmware_id/output hashes and coverage VDB/cm_name. It does not store
  license/credential values.
- A per test/seed lock protects the legacy canonical log path
  (`work/logs/<test>_seed<seed>.log`). A concurrent duplicate run uses a unique
  suffixed log path and `cm_name` so logs and VDB test data are not overwritten.
- PASS requires simulator exit 0, fresh non-empty log, final UVM summary
  ERROR/FATAL = 0, completion markers (`UVM Report Summary`, `[TEST_DONE]`,
  normal `$finish` from `uvm_root.svh`), `[SB_SUMMARY]`, and no fatal/timeout.
- Runner wall-clock timeout: `SIM_TIMEOUT_SEC` (default 300s) wraps the
  simulator with `timeout`; exit 124/137 records `runner_wall_clock_timeout`.
- `tb_top` simulation-time watchdog: `+MAX_SIM_NS` (default 20ms) triggers
  `$fatal` with a `Fatal:` signature; clock-stop cases are bounded by the
  runner wall-clock timeout.

Log parser:

```bash
python3 06_Tools_and_Scripts/python/parse_logs.py <log_or_dir> [...]
python3 06_Tools_and_Scripts/python/parse_logs.py --check <log>
```

Empty directories/missing logs/non-zero errors return non-zero.

Regression:

```bash
python3 06_Tools_and_Scripts/regression/regress.py --suite tooling_selftest --no-compile
python3 06_Tools_and_Scripts/regression/regress.py --suite env_selftest
python3 06_Tools_and_Scripts/regression/regress.py --suite ip_directed
python3 06_Tools_and_Scripts/regression/regress.py --suite soc_smoke
python3 06_Tools_and_Scripts/regression/regress.py --suite soc_directed
python3 06_Tools_and_Scripts/regression/regress.py --suite nightly_random --seeds 1,2,3
./06_Tools_and_Scripts/ci/run_ci.sh tooling|smoke|directed|nightly|all
```

Layered suites are defined in `05_Verification/06_Testplan/test_manifest.json`
(schema v2: test_id/class/scope/implemented/status/firmware/parameters/seeds/
timeout/expected_checks/coverage_goals/coverage_eligible plus `suites`).
Required tests missing or unimplemented fail the gate; SKIP/NOT_IMPLEMENTED are
reported separately and not counted as PASS. Compatibility aliases `smoke`,
`module`, `soc`, `stress`, `ip_bench`, `all` remain. `--seeds` defaults to each
test's manifest seeds (nightly_random uses seeds 1,2,3). Runner ensures build once
unless `--no-compile`, removes stale logs, runs tests, copies fresh logs, re-checks
`parse_logs.py --check`, and writes summaries with PASS/FAIL/SKIP/NOT_IMPLEMENTED
counts under `07_Regression_Result/`.

Tooling selftest (`06_Tools_and_Scripts/tests/tooling_selftest.py`, also
`make tooling_selftest`): 27 fixtures covering parser failure matrix, result
exit-code/timeout reasons, firmware/build manifest freshness/mutation/missing
outputs, manifest schema/class existence, and lint non-placeholder failure
behavior; does not require VCS simulation.

Per-run `result.json` records run/test/seed/scope/coverage_eligible,
git commit+dirty, tool VCS/UVM version, exact command, timing, exit code, UVM
counts, firmware status, checker/scoreboard/bridge/pending flags, log path and
per-run coverage snapshot path. `run_test.sh` snapshots this run's coverage
testdata under its isolated `work/runs/<run_id>/coverage_testdata/`.

`env_selftest` (env/protocol/completion/memory/timer-oracle/bridge selftests +
fw_fail) and `tooling_selftest` are not DUT pass coverage; `ip_directed` has
standalone active Timer APB, SRAM AXI, ROM AXI and AXI->AHB->APB bridge/subsystem
benches (main SoC CPU stays in reset); `nightly_random` runs scenario 7 seeded
random SRAM/Timer traffic. DMA/power are NOT_IMPLEMENTED/out-of-scope in manifest.

## Other scripts

- `coverage/gen_coverage_report.sh` — EV-11 coverage merge/report: calls
  `merge_coverage.py` to select only PASS, coverage_eligible, build/firmware/cov-
  compatible per-run snapshots, copies them into a temporary VDB, runs urg
  (`-format both`), writes `05_Verification/05_Coverage/coverage_report/` and
  `coverage_merge_manifest.json` (selected run IDs/excluded reasons); then
  `extract_assertion_activation.py` parses `asserts.txt` into
  `assertion_activation.{json,md}` recording attempts/real successes/vacuous SVA.
- `coverage/merge_coverage.py`, `coverage/extract_assertion_activation.py` — see above.
- `ci/run_ci.sh` — layered CI stages `tooling`, `smoke`, `directed`, `nightly`, `all`
  writing logs under `07_Regression_Result/ci_<stage>_<timestamp>/`.
- `lint/lint.sh` — SpyGlass `lint/lint_rtl` one-click flow (expands the VCS-style
  filelist, runs `sg_shell`, writes `08_Analysis_and_Signoff/01_Lint_Report/lint_rtl.rpt`;
  also `make lint`). Exit codes: 0 clean, 2 Fatal/Error reported, 1 tool failure.
- `formal/`, `cdc/`, `rdc/`, `upf/` — placeholders/docs; a
  placeholder that performs no actual check must not be reported as a passing
  signoff check (EV-12).
