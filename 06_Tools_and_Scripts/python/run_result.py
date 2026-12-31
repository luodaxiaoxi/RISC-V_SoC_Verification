#!/usr/bin/env python3
"""Write a per-run result.json record.

The record combines simulation exit code, parsed UVM log result, build/firmware
manifest identities and the exact simulation command. It never records license
or credential environment variables.
"""
import argparse
import hashlib
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import parse_logs


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def load_json(path):
    if path and os.path.isfile(path):
        try:
            with open(path) as fh:
                return json.load(fh)
        except Exception:
            return None
    return None


def write_json_atomic(path, data):
    directory = os.path.dirname(os.path.abspath(path))
    if directory and not os.path.isdir(directory):
        os.makedirs(directory)
    tmp = path + ".tmp.%d" % os.getpid()
    with open(tmp, "w") as fh:
        json.dump(data, fh, indent=2, sort_keys=True)
        fh.write("\n")
    os.replace(tmp, path)


def cmd_write(args):
    parsed = parse_logs.parse_log(args.log)
    reasons = list(parsed["reasons"])
    if args.sim_exit_code != 0:
        reasons.append("simulator_exit=%d" % args.sim_exit_code)
        if args.sim_exit_code in (124, 137):
            reasons.append("runner_wall_clock_timeout")
    passed = parsed["pass"] and args.sim_exit_code == 0 and not reasons

    build = load_json(args.build_manifest) or {}
    fw = load_json(args.firmware_manifest) or {}
    fw_outputs = {}
    for key, filename in (("elf", "test_min.elf"),
                          ("inst_pat", "inst.pat"),
                          ("data_pat", "data.pat")):
        ap = os.path.join(args.fw_dir, filename) if args.fw_dir else ""
        if ap and os.path.isfile(ap):
            fw_outputs[key] = {"path": ap, "sha256": sha256_file(ap),
                               "size": os.path.getsize(ap)}
        else:
            fw_outputs[key] = {"path": ap, "sha256": None, "size": None}

    log_info = {"path": args.log, "exists": os.path.isfile(args.log)}
    if log_info["exists"]:
        log_info["size"] = os.path.getsize(args.log)
        log_info["sha256"] = sha256_file(args.log)
    else:
        log_info["size"] = None
        log_info["sha256"] = None
    try:
        elapsed_sec = int(args.elapsed_sec)
    except (TypeError, ValueError):
        elapsed_sec = args.elapsed_sec

    result = {
        "schema_version": 1,
        "run_id": args.run_id,
        "test": args.test,
        "seed": args.seed,
        "status": "PASS" if passed else "FAIL",
        "reasons": reasons,
        "sim_exit_code": args.sim_exit_code,
        "command": args.cmd_arg or [],
        "log": log_info,
        "uvm": {
            "error": parsed["uvm_error"],
            "fatal": parsed["uvm_fatal"],
            "warning": parsed["uvm_warning"],
            "summaries": parsed["summaries"],
        },
        "scope": getattr(args, "scope", "unknown"),
        "coverage_eligible": bool(int(getattr(args, "coverage_eligible", "0") or 0)),
        "git": {"commit": getattr(args, "git_commit", "") or "unknown",
                "dirty": bool(int(getattr(args, "git_dirty", "0") or 0))},
        "tool": {
            "simulator": "Synopsys VCS-MX",
            "vcs_version": ((build.get("vcs") or {}).get("version") or
                            (fw.get("tool") or {}).get("version")),
            "uvm": "1.2",
        },
        "checks": {
            "uvm_report_summary": parsed["has_summary"],
            "final_summary_complete": parsed["summary_complete"],
            "test_completion_markers": (parsed["has_test_done"] and
                                        parsed["has_finish"]),
            "scoreboard_summary": parsed["has_scoreboard"],
            "simulator_fatal": parsed["sim_fatal"],
            "timeout": parsed["timeout"],
            "firmware_done": parsed["firmware_done"],
            "firmware_pass": parsed["firmware_pass"],
            "firmware_status": parsed.get("firmware_status"),
            "bridge_summary": parsed.get("has_bridge_summary", False),
            "bridge_mismatches": parsed.get("bridge_mismatches"),
            "pending_transactions": {
                "axi": parsed["pending_axi"],
                "apb": parsed["pending_apb"],
                "checked": parsed["pending_axi"] is not None,
            },
        },
        "build": {
            "manifest": args.build_manifest,
            "build_id": build.get("build_id"),
            "cov": build.get("cov"),
            "vcs_version": (build.get("vcs") or {}).get("version"),
        },
        "firmware": {
            "manifest": args.firmware_manifest,
            "firmware_id": fw.get("firmware_id"),
            "outputs": fw_outputs,
        },
        "coverage": {
            "cm_name": args.cm_name,
            "vdb": args.coverage_vdb,
            "snapshot": getattr(args, "coverage_snapshot", ""),
            "snapshot_present": bool(getattr(args, "coverage_snapshot", "") and
                                     os.path.isdir(getattr(args, "coverage_snapshot", ""))),
        },
        "timing": {
            "start": args.start,
            "end": args.end,
            "elapsed_sec": elapsed_sec,
        },
        "written_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    }
    write_json_atomic(args.output, result)
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    sub = ap.add_subparsers(dest="cmd")
    p = sub.add_parser("write")
    p.add_argument("--output", required=True)
    p.add_argument("--run-id", required=True)
    p.add_argument("--test", required=True)
    p.add_argument("--seed", required=True)
    p.add_argument("--log", required=True)
    p.add_argument("--sim-exit-code", type=int, required=True)
    p.add_argument("--start", default="")
    p.add_argument("--end", default="")
    p.add_argument("--elapsed-sec", default="")
    p.add_argument("--build-manifest", default="")
    p.add_argument("--firmware-manifest", default="")
    p.add_argument("--fw-dir", default="")
    p.add_argument("--cm-name", default="")
    p.add_argument("--coverage-vdb", default="")
    p.add_argument("--scope", default="unknown")
    p.add_argument("--coverage-eligible", default="0")
    p.add_argument("--git-commit", default="")
    p.add_argument("--git-dirty", default="0")
    p.add_argument("--coverage-snapshot", default="")
    p.add_argument("--cmd-arg", action="append", default=[])
    p.set_defaults(func=cmd_write)
    args = ap.parse_args()
    if not getattr(args, "func", None):
        ap.print_help()
        return 1
    return args.func(args)


if __name__ == "__main__":
    sys.exit(main())
