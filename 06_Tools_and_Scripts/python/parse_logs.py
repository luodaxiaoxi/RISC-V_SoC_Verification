#!/usr/bin/env python3
"""Parse UVM simulation logs and judge PASS/FAIL.

A test is PASS only when ALL of the following are true:
  - the log file exists and is non-empty
  - the final UVM Report Summary has UVM_ERROR == 0 and UVM_FATAL == 0
    (if several summaries exist, only the last one is used)
  - explicit test completion markers are present:
      * UVM Report Summary
      * [TEST_DONE] objection-drain message
      * normal $finish called from uvm_root.svh
  - the scoreboard check summary [SB_SUMMARY] is present
  - no simulator fatal-error or timeout signature is present

Usage:
  parse_logs.py <log_file_or_dir> [...]   # summary table; exit 0 only if all PASS
  parse_logs.py --check <log_file>        # single-log check; exit 0 PASS / 1 FAIL
"""
import os
import re
import sys

SUMMARY_RE = re.compile(r"UVM\s+Report\s+Summary")
TEST_DONE_RE = re.compile(r"\[TEST_DONE\]\s+'run'\s+phase\s+is\s+ready")
FINISH_RE = re.compile(r"\$finish called from file .*uvm_root\.svh")
SCOREBOARD_RE = re.compile(r"\[SB_SUMMARY\]")
BRIDGE_SUMMARY_RE = re.compile(r"\[BRG_SUMMARY\]")
TIMEOUT_RE = re.compile(
    r"\b(?:timeout|timed\s*out)\b|meeting\s+max\s+simulation\s+time",
    re.IGNORECASE,
)
SIM_FATAL_RE = re.compile(
    r"^\s*(?:\*\*\s*|--\s*)?fatal\s*(?::|\[|error\b)"
    r"|\bfatal\s+error\b"
    r"|\bsimulation\s+(?:aborted|terminated)\b"
    r"|\bsegmentation\s+fault\b"
    r"|^UVM_FATAL\s+(?!:)",
    re.IGNORECASE | re.MULTILINE,
)


def parse_identity(path, txt):
    test = ""
    m = re.search(r"UVM_TESTNAME=(\w+)", txt)
    if m:
        test = m.group(1)
    if not test:
        base = os.path.basename(path)
        base = re.sub(r"\.log$", "", base)
        base = re.sub(r"_seed\d+$", "", base)
        test = base
    seed = ""
    m = re.search(r"_seed(\d+)(?:\.log)?$", os.path.basename(path))
    if m:
        seed = m.group(1)
    else:
        m = re.search(r"ntb_random_seed=(\d+)", txt)
        if m:
            seed = m.group(1)
    return test, seed


def last_summary_counts(txt):
    """Return (error, fatal, warning, n_summaries) from the FINAL summary."""
    marks = list(SUMMARY_RE.finditer(txt))
    if not marks:
        return None, None, None, 0
    tail = txt[marks[-1].end():]
    errs = re.findall(r"UVM_ERROR\s*:\s*(\d+)", tail)
    fats = re.findall(r"UVM_FATAL\s*:\s*(\d+)", tail)
    warns = re.findall(r"UVM_WARNING\s*:\s*(\d+)", tail)
    err = int(errs[-1]) if errs else None
    fat = int(fats[-1]) if fats else None
    warn = int(warns[-1]) if warns else None
    return err, fat, warn, len(marks)


def parse_log(path):
    test, seed = parse_identity(path, "")
    res = {
        "file": path,
        "test": test,
        "seed": seed,
        "uvm_error": None,
        "uvm_fatal": None,
        "uvm_warning": None,
        "summaries": 0,
        "summary_complete": False,
        "has_summary": False,
        "has_test_done": False,
        "has_finish": False,
        "has_scoreboard": False,
        "has_bridge_summary": False,
        "bridge_mismatches": None,
        "firmware_status": None,
        "sim_fatal": False,
        "timeout": False,
        "firmware_done": None,
        "firmware_pass": None,
        "pending_axi": None,
        "pending_apb": None,
        "reasons": [],
        "pass": False,
    }
    if not os.path.isfile(path):
        res["reasons"].append("log file missing")
        return res
    try:
        txt = open(path, errors="ignore").read()
    except OSError as exc:
        res["reasons"].append("cannot read log: %s" % exc)
        return res
    if not txt.strip():
        res["reasons"].append("log file empty")
        return res

    test, seed = parse_identity(path, txt)
    res["test"] = test
    res["seed"] = seed

    err, fat, warn, n_sum = last_summary_counts(txt)
    res["uvm_error"] = err
    res["uvm_fatal"] = fat
    res["uvm_warning"] = warn
    res["summaries"] = n_sum
    res["has_summary"] = n_sum > 0
    res["summary_complete"] = (n_sum > 0 and err is not None and fat is not None)
    res["has_test_done"] = bool(TEST_DONE_RE.search(txt))
    res["has_finish"] = bool(FINISH_RE.search(txt))
    res["has_scoreboard"] = bool(SCOREBOARD_RE.search(txt))
    res["has_bridge_summary"] = bool(BRIDGE_SUMMARY_RE.search(txt))
    mb = re.search(r"\[BRG_SUMMARY\][^\n]*mismatches=(\d+)", txt)
    if mb:
        res["bridge_mismatches"] = int(mb.group(1))
    ms = re.search(r"Completion accepted:.*status=(\w+)", txt)
    if ms:
        res["firmware_status"] = ms.group(1)
    res["sim_fatal"] = bool(SIM_FATAL_RE.search(txt))
    res["timeout"] = bool(TIMEOUT_RE.search(txt))

    m = re.search(r"FW\s*:\s*done=(\d)\s+pass=(\d)", txt)
    if m:
        res["firmware_done"] = bool(int(m.group(1)))
        res["firmware_pass"] = bool(int(m.group(2)))
    elif re.search(r"Firmware finished:\s*PASS", txt):
        res["firmware_pass"] = True
    elif re.search(r"Firmware did not pass", txt):
        res["firmware_pass"] = False

    m = re.search(r"PEND:\s*axi=(\d+)\s+apb=(\d+)", txt)
    if m:
        res["pending_axi"] = int(m.group(1))
        res["pending_apb"] = int(m.group(2))
        if res["pending_axi"] != 0 or res["pending_apb"] != 0:
            res["reasons"].append("pending transactions ax=%d apb=%d" %
                                  (res["pending_axi"], res["pending_apb"]))

    if n_sum == 0:
        res["reasons"].append("missing UVM Report Summary")
    elif err is None or fat is None:
        res["reasons"].append("incomplete final UVM Report Summary")
    else:
        if err != 0:
            res["reasons"].append("UVM_ERROR=%d" % err)
        if fat != 0:
            res["reasons"].append("UVM_FATAL=%d" % fat)

    if not TEST_DONE_RE.search(txt):
        res["reasons"].append("missing Test Completion marker ([TEST_DONE])")
    if not FINISH_RE.search(txt):
        res["reasons"].append("missing normal UVM finish ($finish from uvm_root.svh)")
    if not SCOREBOARD_RE.search(txt):
        res["reasons"].append("missing scoreboard check summary ([SB_SUMMARY])")
    if SIM_FATAL_RE.search(txt):
        res["reasons"].append("simulator fatal error detected")
    if TIMEOUT_RE.search(txt):
        res["reasons"].append("timeout detected")

    res["pass"] = len(res["reasons"]) == 0
    return res


def check_single(path):
    r = parse_log(path)
    if r["pass"]:
        print("PASS %s seed=%s" % (r["test"], r["seed"]))
        return 0
    reasons = "; ".join(r["reasons"]) or "unknown failure"
    print("FAIL %s seed=%s reasons: %s" % (r["test"], r["seed"], reasons))
    return 1


def main():
    argv = sys.argv[1:]
    if not argv:
        print(__doc__)
        sys.exit(1)
    if argv[0] == "--check":
        if len(argv) != 2:
            print("Usage: parse_logs.py --check <log_file>")
            sys.exit(1)
        sys.exit(check_single(argv[1]))

    files = []
    for target in argv:
        if os.path.isdir(target):
            for name in sorted(os.listdir(target)):
                if name.endswith(".log"):
                    files.append(os.path.join(target, name))
        else:
            # Keep missing paths so they are reported and counted as FAIL.
            files.append(target)

    if not files:
        print("FAIL: no log files found in: %s" % " ".join(argv))
        print("TOTAL: 0  PASS: 0  FAIL: 0")
        sys.exit(1)

    print("%-25s %-6s %-6s %-6s %-5s %s" %
          ("TEST", "SEED", "ERROR", "FATAL", "RESULT", "REASON"))
    print("-" * 72)
    n_pass = n_fail = 0
    for path in files:
        r = parse_log(path)
        status = "PASS" if r["pass"] else "FAIL"
        if r["pass"]:
            n_pass += 1
        else:
            n_fail += 1
        reason = "" if r["pass"] else "; ".join(r["reasons"])
        print("%-25s %-6s %-6s %-6s %-5s %s" %
              (r["test"], r["seed"], str(r["uvm_error"]),
               str(r["uvm_fatal"]), status, reason))
    print("-" * 72)
    print("TOTAL: %d  PASS: %d  FAIL: %d" % (len(files), n_pass, n_fail))
    sys.exit(0 if (n_fail == 0 and len(files) > 0) else 1)


if __name__ == "__main__":
    main()
