#!/usr/bin/env python3
"""EV-11 coverage merge/report with explicit run selection and compatibility.

Policy:
  - only PASS runs with coverage_eligible=true and existing per-run testdata
    snapshot are merged;
  - all merged runs must have the same build_id, firmware_id and cov option as
    the current build/firmware manifests;
  - framework/selftest runs (coverage_eligible=false), NOT_IMPLEMENTED
    placeholders and failed runs are excluded and counted in the manifest;
  - every selected run_id/cm_name/test/seed/git/snapshot is recorded in
    coverage_merge_manifest.json next to the report.

The merged VDB is built from the isolated per-run snapshots under
05_Verification/work/runs/<run_id>/coverage_testdata, not from the
accumulated global simv_uvm.vdb.
"""
import argparse
import glob
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time


def load_json(path):
    if path and os.path.isfile(path):
        with open(path) as fh:
            return json.load(fh)
    return {}


def write_json(path, data):
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    tmp = path + ".tmp.%d" % os.getpid()
    with open(tmp, "w") as fh:
        json.dump(data, fh, indent=2, sort_keys=True)
        fh.write("\n")
    os.replace(tmp, path)


def sha256_dir(path):
    h = hashlib.sha256()
    for root, _, files in sorted(os.walk(path)):
        for name in sorted(files):
            fp = os.path.join(root, name)
            rel = os.path.relpath(fp, path)
            h.update(rel.encode())
            with open(fp, "rb") as fh:
                h.update(fh.read())
    return h.hexdigest()


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--project-root", default="")
    ap.add_argument("--work-dir", default="")
    ap.add_argument("--report-dir", default="")
    ap.add_argument("--merge-manifest", default="")
    ap.add_argument("--runs", default="", help="optional comma-separated run_id allow-list")
    ap.add_argument("--allow-missing-coverage", action="store_true")
    args = ap.parse_args()

    script_dir = os.path.dirname(os.path.abspath(__file__))
    root = args.project_root or os.path.abspath(os.path.join(script_dir, "..", ".."))
    work = args.work_dir or os.path.join(root, "05_Verification", "work")
    report_dir = args.report_dir or os.path.join(root, "05_Verification", "05_Coverage",
                                                 "coverage_report")
    merge_manifest = args.merge_manifest or os.path.join(
        root, "05_Verification", "05_Coverage", "coverage_merge_manifest.json")

    build = load_json(os.path.join(work, "build_manifest.json"))
    fw = load_json(os.path.join(root, "sw", "build", "firmware_manifest.json"))
    cur_build_id = build.get("build_id")
    cur_fw_id = fw.get("firmware_id")
    cur_cov = int(build.get("cov", 0))
    allow_runs = set(x.strip() for x in args.runs.split(",") if x.strip())

    results = []
    for path in sorted(glob.glob(os.path.join(work, "runs", "*", "result.json"))):
        try:
            with open(path) as fh:
                r = json.load(fh)
        except Exception:
            continue
        results.append((path, r))

    selected = []
    excluded = []
    for path, r in results:
        run_id = r.get("run_id", "")
        reason = None
        if allow_runs and run_id not in allow_runs:
            reason = "not_in_allow_list"
        elif r.get("status") != "PASS":
            reason = "run_not_pass"
        elif not r.get("coverage_eligible", False):
            reason = "not_dut_coverage_eligible"
        elif (r.get("build") or {}).get("build_id") != cur_build_id:
            reason = "build_id_mismatch"
        elif (r.get("firmware") or {}).get("firmware_id") != cur_fw_id:
            reason = "firmware_id_mismatch"
        elif int((r.get("build") or {}).get("cov") or -1) != cur_cov:
            reason = "cov_option_mismatch"
        else:
            snap = (r.get("coverage") or {}).get("snapshot", "")
            cm = (r.get("coverage") or {}).get("cm_name", "")
            if not snap or not cm or not os.path.isdir(snap):
                reason = "coverage_snapshot_missing"
        if reason:
            excluded.append({"run_id": run_id, "test": r.get("test"),
                             "scope": r.get("scope"), "status": r.get("status"),
                             "reason": reason})
            continue
        snap = r["coverage"]["snapshot"]
        cm = r["coverage"]["cm_name"]
        selected.append({
            "run_id": run_id,
            "test": r.get("test"),
            "seed": r.get("seed"),
            "scope": r.get("scope"),
            "cm_name": cm,
            "snapshot": snap,
            "snapshot_sha256": sha256_dir(snap),
            "build_id": (r.get("build") or {}).get("build_id"),
            "firmware_id": (r.get("firmware") or {}).get("firmware_id"),
            "git_commit": (r.get("git") or {}).get("commit"),
            "log": (r.get("log") or {}).get("path"),
        })

    manifest = {
        "schema_version": 1,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "project_root": root,
        "policy": "PASS + coverage_eligible + matching build_id/firmware_id/cov + per-run snapshot",
        "current_build": {"build_id": cur_build_id, "cov": cur_cov,
                          "vcs_version": (build.get("vcs") or {}).get("version")},
        "current_firmware_id": cur_fw_id,
        "selected_runs": selected,
        "excluded_runs": excluded,
        "selected_count": len(selected),
        "excluded_count": len(excluded),
    }

    if not selected:
        write_json(merge_manifest, manifest)
        print("[coverage] FAIL: no eligible runs to merge (see %s)" % merge_manifest)
        sys.exit(1)

    tmp_root = tempfile.mkdtemp(prefix="soc_cov_merge_", dir=work)
    merged_vdb = os.path.join(tmp_root, "merged.vdb")
    td_root = os.path.join(merged_vdb, "snps", "coverage", "db", "testdata")
    os.makedirs(td_root)
    for rec in selected:
        dst = os.path.join(td_root, rec["cm_name"])
        shutil.copytree(rec["snapshot"], dst)

    vcs_home = os.environ.get("VCS_HOME", "/home/synopsys/vcs-mx/O-2018.09-1")
    urg = os.path.join(vcs_home, "bin", "urg")
    if not os.path.isfile(urg):
        urg = shutil.which("urg") or "urg"
    os.makedirs(report_dir, exist_ok=True)
    # Remove old generated report content while keeping directory
    for name in os.listdir(report_dir):
        p = os.path.join(report_dir, name)
        if os.path.isdir(p):
            shutil.rmtree(p)
        else:
            os.remove(p)

    cmd = [urg, "-dir", merged_vdb, "-report", report_dir, "-format", "both"]
    log_path = os.path.join(work, "urg.log")
    with open(log_path, "w") as lf:
        rc = subprocess.call(cmd, stdout=lf, stderr=subprocess.STDOUT)
    manifest["urg_command"] = cmd
    manifest["urg_exit_code"] = rc
    manifest["report_dir"] = report_dir
    manifest["urg_log"] = log_path
    manifest["merged_vdb"] = merged_vdb

    summary = ""
    dash_txt = os.path.join(report_dir, "dashboard.txt")
    if os.path.isfile(dash_txt):
        t = open(dash_txt, errors="ignore").read()
        m = re.search(r"Number of tests:\s*(\d+).*?Total Coverage Summary\s+\n\s*SCORE\s+ASSERT\s+GROUP\s+\n\s*([0-9.]+)\s+([0-9.]+)\s+([0-9.]+)", t, re.S)
        if m:
            summary = ("Number of tests: %s | SCORE=%s ASSERT=%s GROUP=%s\n" %
                       (m.group(1), m.group(2), m.group(3), m.group(4)))
        else:
            summary = t[:400] + "\n"
    elif os.path.isfile(os.path.join(report_dir, "dashboard.html")):
        import html
        s = open(os.path.join(report_dir, "dashboard.html"), errors="ignore").read()
        t = html.unescape(re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", s)))
        m = re.search(r"Number of tests:\s*(\d+)\s+Total Coverage Summary\s+SCORE\s+(\S+)\s+(\S+)\s+([0-9.]+)", t)
        summary = (m.group(0) if m else t[:300]) + "\n"
    if summary:
        with open(os.path.join(report_dir, "summary.txt"), "w") as fh:
            fh.write(summary)
    manifest["summary"] = summary.strip()
    # Capture assertion coverage/extract if present in report dir
    assert_candidates = []
    for rootdir, _, files in os.walk(report_dir):
        for name in files:
            if "assert" in name.lower() and name.endswith((".txt", ".html")):
                assert_candidates.append(os.path.join(rootdir, name))
    manifest["assertion_report_files"] = sorted(assert_candidates)
    write_json(merge_manifest, manifest)
    shutil.rmtree(tmp_root, ignore_errors=True)

    print("[coverage] merged %d runs (excluded %d), report=%s" %
          (len(selected), len(excluded), report_dir))
    if summary:
        print("[coverage]", summary.strip())
    if rc != 0:
        print("[coverage] FAIL: urg exit=%d; see %s" % (rc, log_path))
        sys.exit(1)
    if not args.allow_missing_coverage and not summary:
        print("[coverage] FAIL: no summary/dashboard generated")
        sys.exit(1)
    return 0


if __name__ == "__main__":
    sys.exit(main())
