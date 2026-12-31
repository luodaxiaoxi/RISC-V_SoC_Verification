#!/usr/bin/env python3
"""EV-12 tooling selftest: parser/manifest/build fixtures and static checks.

This test does not run VCS simulation. It verifies the non-simulation parts of
the trusted result/build flow:
  - parse_logs.py fixture matrix (valid/missing summary/multi summary/empty/
    pending/fatal/timeout/completion markers)
  - run_result.py exit-code and reason propagation (including timeout exit 124)
  - build_manifest.py firmware/build fixtures (fresh/stale/missing/mutation)
  - manifest schema/class existence validation
  - lint placeholder/error behavior: a tool run that performs no valid check
    must not report CLEAN/PASS.
"""
import argparse
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
DEFAULT_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
PARSE_LOGS = "06_Tools_and_Scripts/python/parse_logs.py"
RUN_RESULT = "06_Tools_and_Scripts/python/run_result.py"
BUILD_MANIFEST = "06_Tools_and_Scripts/python/build_manifest.py"
LINT_SH = "06_Tools_and_Scripts/lint/lint.sh"
MANIFEST = "05_Verification/06_Testplan/test_manifest.json"

VALID_LOG = """UVM_INFO test.svh(1) @ 0: reporter [SB_SUMMARY] ok
UVM_INFO ... [TEST_DONE] 'run' phase is ready to proceed to the 'extract' phase
--- UVM Report Summary ---
** Report counts by severity
UVM_INFO :    1
UVM_WARNING :    0
UVM_ERROR :    0
UVM_FATAL :    0
$finish called from file "/vcs/etc/uvm-1.2/base/uvm_root.svh", line 527.
"""


def run(cmd, env=None, cwd=None):
    p = subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                       universal_newlines=True, env=env, cwd=cwd)
    return p.returncode, p.stdout


def touch_exec(path, text="#!/bin/sh\nexit 0\n"):
    with open(path, "w") as fh:
        fh.write(text)
    os.chmod(path, 0o755)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--project-root", default=DEFAULT_ROOT)
    ap.add_argument("--json-out", default="")
    args = ap.parse_args()
    root = os.path.abspath(args.project_root)
    failures = []
    cases = []
    tmp = tempfile.mkdtemp(prefix="soc_tooling_selftest_")

    def check(name, cond, detail=""):
        cases.append({"name": name, "status": "PASS" if cond else "FAIL",
                      "detail": detail})
        if not cond:
            failures.append("%s: %s" % (name, detail))
        print("%s %s%s" % ("PASS" if cond else "FAIL", name,
                           (" (" + detail + ")") if detail and not cond else ""))

    parse = os.path.join(root, PARSE_LOGS)
    runres = os.path.join(root, RUN_RESULT)
    buildpy = os.path.join(root, BUILD_MANIFEST)

    # ---------------- parser fixtures ----------------
    def parse_case(name, content, expect_pass, extra_env=None):
        path = os.path.join(tmp, name + ".log")
        if content is not None:
            with open(path, "w") as fh:
                fh.write(content)
        rc, out = run([sys.executable, parse, "--check", path])
        check("parser:" + name, (rc == 0) == expect_pass,
              "rc=%d out=%s" % (rc, out.strip()[:160]))
        return path

    valid_path = parse_case("valid", VALID_LOG, True)
    parse_case("missing_log", None, False)
    parse_case("empty", "", False)
    parse_case("missing_summary", VALID_LOG.split("--- UVM Report Summary ---")[0], False)
    multi = VALID_LOG + "\n--- UVM Report Summary ---\nUVM_ERROR :    3\nUVM_FATAL :    0\n"
    parse_case("multi_summary_last_fails", multi, False)
    parse_case("pending_nonzero",
               VALID_LOG.replace("[SB_SUMMARY] ok", "[SB_SUMMARY] ok\n  PEND: axi=1 apb=0"), False)
    parse_case("missing_test_done",
               VALID_LOG.replace("[TEST_DONE] 'run' phase is ready to proceed to the 'extract' phase\n", ""), False)
    parse_case("missing_finish",
               VALID_LOG.replace("$finish called from file \"/vcs/etc/uvm-1.2/base/uvm_root.svh\", line 527.\n", ""), False)
    parse_case("sim_fatal",
               VALID_LOG + "\nFATAL: simulation-time watchdog expired at 10\n", False)
    parse_case("timeout_text", VALID_LOG + "\nrunner timeout detected\n", False)

    # ---------------- run_result exit-code fixtures ----------------
    def result_case(name, log_path, exit_code, expect_pass, expect_reason=None):
        outp = os.path.join(tmp, name + ".json")
        rc, out = run([sys.executable, runres, "write", "--output", outp,
                       "--run-id", name, "--test", name, "--seed", "1",
                       "--log", log_path, "--sim-exit-code", str(exit_code),
                       "--scope", "tooling_selftest", "--coverage-eligible", "0",
                       "--git-commit", "test"])
        ok = (rc == 0) and os.path.isfile(outp)
        data = json.load(open(outp)) if ok else {}
        good = ok and ((data.get("status") == "PASS") == expect_pass)
        if expect_reason:
            good = good and (expect_reason in (data.get("reasons") or []))
        check("run_result:" + name, good,
              "rc=%d status=%s reasons=%s" % (rc, data.get("status"), data.get("reasons")))

    result_case("pass", valid_path, 0, True)
    result_case("sim_exit1", valid_path, 1, False, "simulator_exit=1")
    result_case("timeout124", valid_path, 124, False, "runner_wall_clock_timeout")
    result_case("missing_log_result", os.path.join(tmp, "no_such.log"), 0, False)

    # ---------------- manifest/class/static validation ----------------
    sys.path.insert(0, os.path.join(root, "06_Tools_and_Scripts", "regression"))
    try:
        import regress as reg
        data = reg.load_manifest()
        merr, by_id = reg.validate_manifest(data)
        check("manifest:schema", len(merr) == 0, "; ".join(merr[:3]))
    except Exception as exc:
        merr = ["import/load failed: %s" % exc]
        check("manifest:schema", False, str(exc))
        data, by_id = {}, {}

    # Every implemented test class must exist in source under 03_Testcase
    src_blob = ""
    for r, _, files in os.walk(os.path.join(root, "05_Verification", "03_Testcase")):
        for fn in files:
            if fn.endswith((".svh", ".sv")):
                try:
                    src_blob += open(os.path.join(r, fn), errors="ignore").read()
                except Exception:
                    pass
    missing_cls = [t.get("test_id") for t in data.get("tests", [])
                   if t.get("implemented") and
                   ("class %s " % t.get("class", "") not in src_blob)]
    check("manifest:test_classes_exist", len(missing_cls) == 0,
          "missing classes: %s" % missing_cls)

    # Lint failure behavior: missing filelist / missing tool must not report CLEAN
    env = dict(os.environ)
    env["FL"] = os.path.join(tmp, "no_such_filelist.fl")
    rc, out = run([os.path.join(root, LINT_SH)], env=env)
    check("lint:missing_filelist_non_pass",
          rc != 0 and "Status: CLEAN" not in out, "rc=%d" % rc)
    env = dict(os.environ)
    env["SG_SHELL"] = os.path.join(tmp, "no_such_sg_shell")
    rc, out = run([os.path.join(root, LINT_SH)], env=env)
    check("lint:missing_tool_non_pass",
          rc != 0 and "Status: CLEAN" not in out, "rc=%d" % rc)

    # ---------------- firmware manifest fixtures ----------------
    fake_cc = os.path.join(tmp, "fake_cc")
    touch_exec(fake_cc, "#!/bin/sh\necho 'fake-cc version 1.0'\nexit 0\n")
    fake_vcs = os.path.join(tmp, "fake_vcs")
    touch_exec(fake_vcs, "#!/bin/sh\necho 'Compiler version = fake-vcs-1.0'\nexit 0\n")
    fw_dir = os.path.join(tmp, "fw")
    os.makedirs(fw_dir)
    with open(os.path.join(fw_dir, "test_min.elf"), "wb") as fh:
        fh.write(b"\x7fELF" + b"\0" * 60)
    with open(os.path.join(fw_dir, "inst.pat"), "w") as fh:
        fh.write("@00000000  DEADBEEF\n")
    with open(os.path.join(fw_dir, "data.pat"), "w") as fh:
        fh.write("@00000000  01020304\n")
    proj = os.path.join(tmp, "proj")
    os.makedirs(os.path.join(proj, "rtl"))
    with open(os.path.join(proj, "rtl", "top.v"), "w") as fh:
        fh.write("module top; endmodule\n")
    with open(os.path.join(proj, "top.v"), "w") as fh:
        fh.write("// extra source\n")
    fl = os.path.join(proj, "top.fl")
    with open(fl, "w") as fh:
        fh.write("${PROJECT_ROOT}/rtl/top.v\n")
    fw_manifest = os.path.join(fw_dir, "firmware_manifest.json")
    fw_cmd = [sys.executable, buildpy, "fw-write", "--project-root", proj,
              "--build-dir", fw_dir, "--cc", fake_cc,
              "--source", os.path.join(proj, "top.v"),
              "--manifest", fw_manifest]
    rc, out = run(fw_cmd)
    check("build_manifest:fw_write", rc == 0 and os.path.isfile(fw_manifest),
          "rc=%d out=%s" % (rc, out.strip()[:120]))
    rc, out = run([sys.executable, buildpy, "fw-check", "--project-root", proj,
                   "--build-dir", fw_dir, "--manifest", fw_manifest])
    check("build_manifest:fw_fresh", rc == 0, out.strip()[:120])
    # mutate data.pat -> stale
    with open(os.path.join(fw_dir, "data.pat"), "w") as fh:
        fh.write("@00000000  01020305\n")
    rc, out = run([sys.executable, buildpy, "fw-check", "--project-root", proj,
                   "--build-dir", fw_dir, "--manifest", fw_manifest])
    check("build_manifest:fw_output_mutation_stale", rc != 0, out.strip()[:120])
    # missing data.pat -> fw-write fail and no manifest left untouched
    os.remove(os.path.join(fw_dir, "data.pat"))
    m2 = os.path.join(fw_dir, "firmware_manifest_missing.json")
    rc, out = run([sys.executable, buildpy, "fw-write", "--project-root", proj,
                   "--build-dir", fw_dir, "--cc", fake_cc,
                   "--source", os.path.join(proj, "top.v"), "--manifest", m2])
    check("build_manifest:fw_missing_output_fails",
          rc != 0 and not os.path.isfile(m2), "rc=%d" % rc)
    # restore valid firmware for build fixtures
    with open(os.path.join(fw_dir, "data.pat"), "w") as fh:
        fh.write("@00000000  01020304\n")
    run(fw_cmd)

    # ---------------- build manifest fixtures ----------------
    work = os.path.join(tmp, "work")
    os.makedirs(work)
    simv = os.path.join(work, "simv_uvm")
    touch_exec(simv)
    bm = os.path.join(work, "build_manifest.json")
    bcmd = [sys.executable, buildpy, "build-write", "--project-root", proj,
            "--work-dir", work, "--filelist", fl,
            "--source", os.path.join(proj, "top.v"),
            "--vcs", fake_vcs, "--vcs-arg=-full64", "--macro", "M1",
            "--cov", "0", "--firmware-dir", fw_dir,
            "--manifest", bm, "--simv-name", "simv_uvm"]
    rc, out = run(bcmd)
    check("build_manifest:build_write", rc == 0 and os.path.isfile(bm),
          "rc=%d out=%s" % (rc, out.strip()[:120]))
    bcheck = [sys.executable, buildpy, "build-check", "--project-root", proj,
              "--work-dir", work, "--filelist", fl,
              "--source", os.path.join(proj, "top.v"),
              "--vcs", fake_vcs, "--vcs-arg=-full64", "--macro", "M1",
              "--cov", "0", "--firmware-dir", fw_dir,
              "--manifest", bm, "--simv-name", "simv_uvm"]
    rc, out = run(bcheck)
    check("build_manifest:build_fresh", rc == 0, out.strip()[:120])
    # macro/option change -> stale
    bcheck_macro = list(bcheck)
    idx = bcheck_macro.index("M1")
    bcheck_macro[idx] = "M2"
    rc, out = run(bcheck_macro)
    check("build_manifest:build_macro_stale", rc != 0, out.strip()[:120])
    # source mutation -> stale
    with open(os.path.join(proj, "rtl", "top.v"), "a") as fh:
        fh.write("// changed\n")
    rc, out = run(bcheck)
    check("build_manifest:build_source_stale", rc != 0, out.strip()[:120])
    # restore source, then missing simv -> stale
    with open(os.path.join(proj, "rtl", "top.v"), "w") as fh:
        fh.write("module top; endmodule\n")
    os.remove(simv)
    rc, out = run(bcheck)
    check("build_manifest:build_missing_simv_stale", rc != 0, out.strip()[:120])

    shutil.rmtree(tmp, ignore_errors=True)
    passed = sum(1 for c in cases if c["status"] == "PASS")
    failed = len(cases) - passed
    summary = {
        "schema_version": 1,
        "suite": "tooling_selftest",
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "total": len(cases), "pass": passed, "fail": failed,
        "cases": cases,
    }
    if args.json_out:
        os.makedirs(os.path.dirname(os.path.abspath(args.json_out)), exist_ok=True)
        with open(args.json_out, "w") as fh:
            json.dump(summary, fh, indent=2, sort_keys=True)
            fh.write("\n")
    print("TOOLING_SELFTEST total=%d pass=%d fail=%d" % (len(cases), passed, failed))
    sys.exit(0 if failed == 0 else 1)


if __name__ == "__main__":
    main()
