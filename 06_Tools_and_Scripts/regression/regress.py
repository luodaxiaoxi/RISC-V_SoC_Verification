#!/usr/bin/env python3
"""Regression runner for the RISC-V_SoC_Verification UVM environment.

Suites:
  smoke  : soc_smoke_test
  module : bus / memory / interrupt / reset / dma / power
  soc    : all 8 directed tests
  stress : soc_stress_test with multiple seeds

Usage:
  python3 regress.py [--suite smoke|module|soc|stress] [--seeds 1,2,3]
                     [--no-compile]
"""
import argparse
import datetime
import json
import os
import shutil
import subprocess
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
RUN_TEST = os.path.join(PROJECT_ROOT, "06_Tools_and_Scripts", "simulation", "run_test.sh")
COMPILE = os.path.join(PROJECT_ROOT, "06_Tools_and_Scripts", "compile", "compile.sh")
PARSE_LOGS = os.path.join(PROJECT_ROOT, "06_Tools_and_Scripts", "python", "parse_logs.py")
WORK = os.path.join(PROJECT_ROOT, "05_Verification", "work")
RESULT_ROOT = os.path.join(PROJECT_ROOT, "07_Regression_Result")
MANIFEST_PATH = os.path.join(PROJECT_ROOT, "05_Verification", "06_Testplan", "test_manifest.json")

SUITES = {
    "smoke": ["soc_smoke_test"],
    "module": ["soc_bus_test", "soc_memory_test", "soc_interrupt_test",
               "soc_plic_sources_test", "soc_reset_test",
               "soc_error_response_test", "soc_dma_test", "soc_power_test"],
    "soc": ["soc_smoke_test", "soc_bus_test", "soc_memory_test",
            "soc_interrupt_test", "soc_plic_sources_test", "soc_reset_test",
            "soc_error_response_test", "soc_dma_test", "soc_power_test",
            "soc_stress_test"],
    "stress": ["soc_stress_test"],
    "env_selftest": ["soc_env_selftest", "soc_protocol_selftest",
                     "soc_completion_selftest", "soc_memory_selftest",
                     "soc_timer_oracle_selftest", "soc_bridge_selftest",
                     "soc_fw_fail_test"],
    "ip_bench": ["soc_timer_apb_bench_test", "soc_sram_axi_bench_test", "soc_rom_axi_bench_test", "soc_bridge_bench_test"],
}

RESULT_SUBDIR = {
    "smoke": "smoke",
    "module": "module_regression",
    "soc": "soc_regression",
    "stress": "stress",
    "env_selftest": "env_selftest",
    "ip_bench": "ip_bench",
}



def load_manifest_params():
    if not os.path.isfile(MANIFEST_PATH):
        return {}
    try:
        with open(MANIFEST_PATH) as fh:
            data = json.load(fh)
        return {t.get("test_id"): (t.get("parameters") or {}) for t in data.get("tests", [])}
    except Exception:
        return {}


def run(cmd, env=None):
    print("+", " ".join(cmd))
    return subprocess.call(cmd, env=env)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--suite", default="smoke", choices=sorted(SUITES.keys()))
    ap.add_argument("--seeds", default="1")
    ap.add_argument("--no-compile", action="store_true")
    args = ap.parse_args()

    try:
        seeds = [int(s) for s in args.seeds.split(",") if s.strip()]
    except ValueError:
        print("FAIL: invalid --seeds value: %r" % args.seeds)
        sys.exit(1)
    tests = SUITES.get(args.suite, [])
    if not tests or not seeds:
        print("FAIL: empty regression (suite=%s tests=%d seeds=%d)" %
              (args.suite, len(tests), len(seeds)))
        sys.exit(1)
    out_dir = os.path.join(RESULT_ROOT, RESULT_SUBDIR[args.suite])
    os.makedirs(out_dir, exist_ok=True)
    log_dir = os.path.join(WORK, "logs")
    os.makedirs(log_dir, exist_ok=True)

    if not args.no_compile:
        rc = run([COMPILE])
        if rc != 0:
            print("Compile failed")
            sys.exit(1)

    # record seed list
    seed_list_dir = os.path.join(RESULT_ROOT, "seed_list")
    os.makedirs(seed_list_dir, exist_ok=True)
    with open(os.path.join(seed_list_dir, f"seeds_{args.suite}.txt"), "w") as f:
        f.write(",".join(str(s) for s in seeds) + "\n")

    manifest_params = load_manifest_params()
    results = []
    for test in tests:
        for seed in seeds:
            env = dict(os.environ)
            env["LOG_DIR"] = log_dir
            params = manifest_params.get(test, {})
            if "sw_scenario" in params:
                env["SW_SCENARIO"] = str(params["sw_scenario"])
            if "sw_test_id" in params:
                env["SW_TEST_ID"] = str(params["sw_test_id"])
            if "sw_seed" in params:
                env["SW_SEED"] = str(params["sw_seed"])
            log = os.path.join(log_dir, f"{test}_seed{seed}.log")
            dst_log = os.path.join(out_dir, f"{test}_seed{seed}.log")
            # Remove stale logs before the run so an old PASS cannot be reused.
            for stale in (log, dst_log):
                if os.path.exists(stale):
                    os.remove(stale)
            rc = run([RUN_TEST, test, str(seed)], env=env)
            log_ok = os.path.isfile(log) and os.path.getsize(log) > 0
            parse_ok = False
            if log_ok:
                pres = subprocess.run(
                    [sys.executable, PARSE_LOGS, "--check", log],
                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                    universal_newlines=True)
                parse_ok = pres.returncode == 0
                if not parse_ok:
                    print(pres.stdout.strip())
                shutil.copy(log, dst_log)
            else:
                print("[regress] FAIL %s seed=%s: log missing or empty" %
                      (test, seed))
            ok = (rc == 0) and log_ok and parse_ok
            results.append((test, seed, ok))

    if not results:
        print("FAIL: empty regression (no test/seed executed)")
        sys.exit(1)

    n_pass = sum(1 for _, _, ok in results if ok)
    n_fail = len(results) - n_pass
    ts = datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    lines = []
    lines.append("=" * 72)
    lines.append(f"Regression Summary  suite={args.suite}  date={ts}")
    lines.append("=" * 72)
    lines.append(f"{'TEST':<24} {'SEED':<6} {'RESULT'}")
    lines.append("-" * 48)
    for test, seed, ok in results:
        lines.append(f"{test:<24} {seed:<6} {'PASS' if ok else 'FAIL'}")
    lines.append("-" * 48)
    lines.append(f"TOTAL={len(results)}  PASS={n_pass}  FAIL={n_fail}")
    summary = "\n".join(lines) + "\n"
    print(summary)

    sum_dir = os.path.join(RESULT_ROOT, "regression_summary")
    os.makedirs(sum_dir, exist_ok=True)
    with open(os.path.join(sum_dir, f"summary_{args.suite}.txt"), "w") as f:
        f.write(summary)
    with open(os.path.join(sum_dir, "latest_summary.txt"), "w") as f:
        f.write(summary)

    sys.exit(0 if (n_fail == 0 and len(results) > 0) else 1)


if __name__ == "__main__":
    main()
