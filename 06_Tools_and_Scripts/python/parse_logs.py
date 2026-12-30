#!/usr/bin/env python3
"""Parse UVM simulation logs and print a pass/fail summary table.

Usage: parse_logs.py <log_file_or_dir> [...]
"""
import os
import re
import sys


def parse_log(path):
    res = {
        "file": path,
        "test": "",
        "seed": "",
        "uvm_error": None,
        "uvm_fatal": None,
        "uvm_warning": None,
        "pass": False,
    }
    try:
        txt = open(path, errors="ignore").read()
    except OSError:
        return res
    m = re.search(r"UVM_TESTNAME=(\w+)", txt)
    if m:
        res["test"] = m.group(1)
    else:
        m = re.search(r"\[TEST\].*Starting virtual sequence", txt)
        res["test"] = os.path.basename(path)
    m = re.search(r"UVM_ERROR\s*:\s*(\d+)", txt)
    if m:
        res["uvm_error"] = int(m.group(1))
    m = re.search(r"UVM_FATAL\s*:\s*(\d+)", txt)
    if m:
        res["uvm_fatal"] = int(m.group(1))
    m = re.search(r"UVM_WARNING\s*:\s*(\d+)", txt)
    if m:
        res["uvm_warning"] = int(m.group(1))
    if res["uvm_error"] == 0 and res["uvm_fatal"] == 0:
        res["pass"] = True
    return res


def main():
    targets = sys.argv[1:]
    if not targets:
        print(__doc__)
        sys.exit(1)
    files = []
    for t in targets:
        if os.path.isdir(t):
            for f in sorted(os.listdir(t)):
                if f.endswith(".log"):
                    files.append(os.path.join(t, f))
        else:
            files.append(t)

    print(f"{'TEST':<25} {'SEED':<6} {'ERROR':<6} {'FATAL':<6} {'RESULT'}")
    print("-" * 60)
    n_pass = n_fail = 0
    for f in files:
        r = parse_log(f)
        status = "PASS" if r["pass"] else "FAIL"
        if r["pass"]:
            n_pass += 1
        else:
            n_fail += 1
        print(f"{r['test']:<25} {'':<6} {str(r['uvm_error']):<6} "
              f"{str(r['uvm_fatal']):<6} {status}")
    print("-" * 60)
    print(f"TOTAL: {len(files)}  PASS: {n_pass}  FAIL: {n_fail}")
    sys.exit(0 if n_fail == 0 else 1)


if __name__ == "__main__":
    main()
