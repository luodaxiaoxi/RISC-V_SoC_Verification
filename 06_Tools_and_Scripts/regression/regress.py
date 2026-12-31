#!/usr/bin/env python3
"""Layered regression runner for RISC-V_SoC_Verification (EV-12).

Layered suites (defined in 05_Verification/06_Testplan/test_manifest.json):
  tooling_selftest : parser/manifest/build fixtures + static checks (no VCS)
  env_selftest     : environment/checker selftests + firmware FAIL-path test
  ip_directed      : standalone active Timer/SRAM/ROM/bridge benches
  soc_smoke        : minimal SoC smoke
  soc_directed     : directed SoC scenarios (memory/timer/IRQ/PLIC/reset/ERR)
  nightly_random   : seeded randomized scenario 7 (multi-seed)
Compatibility aliases: smoke, module, soc, stress, ip_bench, all.

Required cases that are missing/unimplemented fail the gate; SKIP/NOT_IMPLEMENTED
cases are reported separately and are not counted as PASS evidence.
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

REQUIRED_TEST_FIELDS = [
    "test_id", "class", "scope", "implemented", "status", "firmware",
    "parameters", "seeds", "timeout", "expected_checks", "coverage_goals",
]

RESULT_SUBDIR = {
    "tooling_selftest": "tooling_selftest",
    "env_selftest": "env_selftest",
    "ip_directed": "ip_directed",
    "ip_bench": "ip_directed",
    "soc_smoke": "soc_smoke",
    "smoke": "soc_smoke",
    "soc_directed": "soc_directed",
    "module": "soc_directed",
    "soc": "soc_directed",
    "nightly_random": "nightly_random",
    "stress": "nightly_random",
    "all": "all",
}


def load_manifest():
    with open(MANIFEST_PATH) as fh:
        return json.load(fh)


def validate_manifest(data):
    errors = []
    tests = data.get("tests", [])
    if not isinstance(tests, list) or not tests:
        errors.append("manifest tests list empty/missing")
        return errors, {}
    by_id = {}
    for i, t in enumerate(tests):
        if not isinstance(t, dict):
            errors.append("tests[%d] not object" % i)
            continue
        tid = t.get("test_id", "<missing>")
        for f in REQUIRED_TEST_FIELDS:
            if f not in t:
                errors.append("%s missing field %s" % (tid, f))
        if tid in by_id:
            errors.append("duplicate test_id %s" % tid)
        by_id[tid] = t
        if t.get("implemented") is False and t.get("status") != "NOT_IMPLEMENTED":
            errors.append("%s implemented=false but status=%s" %
                          (tid, t.get("status")))
        if t.get("implemented") is True and t.get("status") != "IMPLEMENTED":
            errors.append("%s implemented=true but status=%s" %
                          (tid, t.get("status")))
        if t.get("implemented") is True and not t.get("expected_checks"):
            errors.append("%s implemented=true but expected_checks empty" % tid)
        if t.get("implemented") is True and t.get("firmware") == "test_min":
            if "sw_scenario" not in (t.get("parameters") or {}):
                errors.append("%s firmware test missing sw_scenario parameter" % tid)
    suites = data.get("suites", {})
    for name, cfg in suites.items():
        if "alias" in cfg:
            if cfg["alias"] not in suites:
                errors.append("suite %s alias target missing: %s" %
                              (name, cfg["alias"]))
        elif "tests" in cfg and cfg["tests"]:
            for tid in cfg["tests"]:
                if tid not in by_id:
                    errors.append("suite %s references unknown test %s" % (name, tid))
    return errors, by_id


def resolve_suite(name, suites):
    seen = set()
    cur = name
    while name in suites and "alias" in suites[name] and cur not in seen:
        seen.add(cur)
        cur = suites[cur]["alias"]
    if cur == "tooling_selftest":
        return suites.get("tooling_selftest", {}), []
    cfg = suites.get(cur)
    if cfg is None:
        return None, []
    return cfg, list(cfg.get("tests", []))


def run(cmd, env=None):
    print("+", " ".join(cmd))
    return subprocess.call(cmd, env=env)


def run_tooling_selftest(cfg, out_dir, seed_list):
    script = os.path.join(PROJECT_ROOT, cfg.get("script",
                          "06_Tools_and_Scripts/tests/tooling_selftest.py"))
    os.makedirs(out_dir, exist_ok=True)
    json_out = os.path.join(out_dir, "tooling_selftest_result.json")
    log_path = os.path.join(out_dir, "tooling_selftest.log")
    if not os.path.isfile(script):
        print("[regress] FAIL tooling_selftest: script missing: %s" % script)
        return [(script, 1, "FAIL")]
    cmd = [sys.executable, script, "--project-root", PROJECT_ROOT,
           "--json-out", json_out]
    with open(log_path, "w") as lf:
        rc = subprocess.call(cmd, stdout=lf, stderr=subprocess.STDOUT)
    try:
        with open(log_path) as lf:
            txt = lf.read()
    except Exception:
        txt = ""
    print(txt.strip())
    ok = (rc == 0)
    return [("tooling_selftest", 1, "PASS" if ok else "FAIL")]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--suite", default="soc_smoke", choices=sorted([
        "tooling_selftest", "env_selftest", "ip_directed", "soc_smoke",
        "soc_directed", "nightly_random", "smoke", "module", "soc",
        "stress", "ip_bench", "all"]))
    ap.add_argument("--seeds", default=None,
                    help="comma-separated seeds; default uses manifest seeds per test")
    ap.add_argument("--no-compile", action="store_true")
    args = ap.parse_args()

    try:
        data = load_manifest()
    except Exception as exc:
        print("FAIL: cannot load manifest %s: %s" % (MANIFEST_PATH, exc))
        sys.exit(1)
    merrors, by_id = validate_manifest(data)
    if merrors:
        print("FAIL: manifest validation errors:")
        for e in merrors:
            print("  -", e)
        sys.exit(1)
    suites = data.get("suites", {})
    cfg, tests = resolve_suite(args.suite, suites)
    if cfg is None:
        print("FAIL: unknown suite %s" % args.suite)
        sys.exit(1)

    seeds_arg = None
    if args.seeds is not None:
        try:
            seeds_arg = [int(s) for s in args.seeds.split(",") if s.strip()]
        except ValueError:
            print("FAIL: invalid --seeds value: %r" % args.seeds)
            sys.exit(1)
        if not seeds_arg:
            print("FAIL: empty seeds")
            sys.exit(1)

    out_dir = os.path.join(RESULT_ROOT, RESULT_SUBDIR.get(args.suite, args.suite))
    os.makedirs(out_dir, exist_ok=True)
    log_dir = os.path.join(WORK, "logs")
    os.makedirs(log_dir, exist_ok=True)
    seed_list_dir = os.path.join(RESULT_ROOT, "seed_list")
    os.makedirs(seed_list_dir, exist_ok=True)
    with open(os.path.join(seed_list_dir, "seeds_%s.txt" % args.suite), "w") as fh:
        if seeds_arg is None:
            allc = []
            for t in tests:
                for s in (by_id.get(t, {}).get("seeds") or [1]):
                    if s not in allc:
                        allc.append(s)
            fh.write(",".join(str(s) for s in allc) + "\n")
        else:
            fh.write(",".join(str(s) for s in seeds_arg) + "\n")

    if cfg.get("kind") == "tooling":
        results = run_tooling_selftest(cfg, out_dir, seed_list_dir)
        summary = format_summary(args.suite, results)
        print(summary)
        write_summary(args.suite, summary)
        sys.exit(0 if all(r[2] == "PASS" for r in results) else 1)

    if not args.no_compile:
        rc = run([COMPILE])
        if rc != 0:
            print("Compile failed")
            sys.exit(1)

    suite_required = bool(cfg.get("required", True))
    results = []
    for test in tests:
        tmeta = by_id.get(test)
        if tmeta is None:
            print("[regress] FAIL %s: missing from manifest (required suite)" % test)
            results.append((test, 0, "FAIL"))
            continue
        if not tmeta.get("implemented", False) or tmeta.get("status") != "IMPLEMENTED":
            status = "NOT_IMPLEMENTED" if tmeta.get("status") == "NOT_IMPLEMENTED" else "SKIP"
            print("[regress] %s %s: %s" % (status, test,
                  tmeta.get("skip_reason", tmeta.get("scope", ""))))
            results.append((test, 0, status))
            if suite_required:
                # Required suite may not silently skip a listed case.
                results.append((test, 0, "FAIL"))
            continue
        test_seeds = seeds_arg if seeds_arg is not None else (tmeta.get("seeds") or [1])
        for seed in test_seeds:
            env = dict(os.environ)
            env["LOG_DIR"] = log_dir
            params = tmeta.get("parameters") or {}
            env["SW_TEST_ID"] = str(params.get("sw_test_id", 1))
            if "sw_scenario" in params:
                env["SW_SCENARIO"] = str(params["sw_scenario"])
            env["SW_SEED"] = str(params.get("sw_seed", seed))
            env["TEST_SCOPE"] = str(tmeta.get("scope", "unknown"))
            env["TEST_COVERAGE_ELIGIBLE"] = "1" if tmeta.get("coverage_eligible", False) else "0"
            log = os.path.join(log_dir, "%s_seed%d.log" % (test, seed))
            dst_log = os.path.join(out_dir, "%s_seed%d.log" % (test, seed))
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
                print("[regress] FAIL %s seed=%s: log missing or empty" % (test, seed))
            ok = (rc == 0) and log_ok and parse_ok
            results.append((test, seed, "PASS" if ok else "FAIL"))

    if not results:
        print("FAIL: empty regression (no test/seed executed)")
        sys.exit(1)
    summary = format_summary(args.suite, results)
    print(summary)
    write_summary(args.suite, summary)
    n_fail = sum(1 for _, _, st in results if st == "FAIL")
    sys.exit(0 if n_fail == 0 else 1)


def format_summary(suite, results):
    n_pass = sum(1 for _, _, st in results if st == "PASS")
    n_fail = sum(1 for _, _, st in results if st == "FAIL")
    n_skip = sum(1 for _, _, st in results if st.startswith("SKIP"))
    n_ni = sum(1 for _, _, st in results if st == "NOT_IMPLEMENTED")
    ts = datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    lines = ["=" * 72,
             "Regression Summary  suite=%s  date=%s" % (suite, ts),
             "=" * 72,
             "%-28s %-6s %s" % ("TEST", "SEED", "RESULT"),
             "-" * 52]
    for test, seed, st in results:
        lines.append("%-28s %-6s %s" % (test, seed, st))
    lines.append("-" * 52)
    lines.append("TOTAL=%d  PASS=%d  FAIL=%d  SKIP=%d  NOT_IMPLEMENTED=%d" %
                 (len(results), n_pass, n_fail, n_skip, n_ni))
    return "\n".join(lines) + "\n"


def write_summary(suite, summary):
    sum_dir = os.path.join(RESULT_ROOT, "regression_summary")
    os.makedirs(sum_dir, exist_ok=True)
    with open(os.path.join(sum_dir, "summary_%s.txt" % suite), "w") as fh:
        fh.write(summary)
    with open(os.path.join(sum_dir, "latest_summary.txt"), "w") as fh:
        fh.write(summary)


if __name__ == "__main__":
    main()
