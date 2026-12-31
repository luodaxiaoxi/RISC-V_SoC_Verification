#!/usr/bin/env python3
"""Parse urg asserts.txt and record SVA attempt/non-vacuous activation evidence.

Outputs JSON + Markdown table. Zero assertion failures alone is not accepted as
activation evidence: each SVA is classified by attempts / real successes /
failures / incomplete, and zero-success (vacuous/uncovered) items are listed
for closure tracking (EV-11 / REQ-COV-004).
"""
import argparse
import json
import os
import re
import sys
import time


def parse_rows(lines, section_name):
    rows = []
    in_sec = False
    for line in lines:
        s = line.rstrip()
        if s.startswith("Assertions Success:") or s.startswith("Assertions Uncovered:") or \
           s.startswith("Assertions Without Attempts:") or s.startswith("Detail Report"):
            in_sec = s.startswith(section_name)
            continue
        if not in_sec:
            continue
        if not s.strip() or s.startswith("ASSERTIONS") or set(s.strip()) == {"-"}:
            continue
        toks = s.rsplit(None, 6)
        if len(toks) != 7:
            continue
        try:
            vals = [int(x) for x in toks[1:]]
        except ValueError:
            continue
        name = toks[0].strip()
        if not name:
            continue
        rows.append({
            "name": name,
            "category": vals[0],
            "severity": vals[1],
            "attempts": vals[2],
            "real_successes": vals[3],
            "failures": vals[4],
            "incomplete": vals[5],
            "section": section_name,
        })
    return rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--report-dir", required=True)
    ap.add_argument("--out-json", required=True)
    ap.add_argument("--out-md", required=True)
    ap.add_argument("--strict", action="store_true",
                    help="fail if DUT SVA has failures or zero real successes")
    args = ap.parse_args()
    txt_path = os.path.join(args.report_dir, "asserts.txt")
    if not os.path.isfile(txt_path):
        print("[assert] FAIL: missing %s (COV=1 with -cm assert required)" % txt_path)
        return 1
    lines = open(txt_path, errors="ignore").readlines()
    recs = []
    seen = {}
    for sec in ("Assertions Success:", "Assertions Uncovered:", "Assertions Without Attempts:"):
        for r in parse_rows(lines, sec):
            key = r["name"]
            if key in seen:
                # Prefer row with non-zero success if duplicated across sections
                if r["real_successes"] > seen[key]["real_successes"]:
                    seen[key] = r
            else:
                seen[key] = r
    recs = sorted(seen.values(), key=lambda r: r["name"])

    dut = [r for r in recs if r["name"].startswith("tb_top.") and "_sva_alt" not in r["name"]]
    alt_selftest = [r for r in recs if r["name"].startswith("tb_top.") and "_sva_alt" in r["name"]]
    active = [r for r in dut if r["failures"] == 0 and r["real_successes"] > 0]
    failed = [r for r in dut if r["failures"] > 0]
    vacuous = [r for r in dut if r["failures"] == 0 and r["real_successes"] == 0]
    no_attempt = [r for r in dut if r["attempts"] == 0]

    data = {
        "schema_version": 1,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "report_dir": args.report_dir,
        "source": txt_path,
        "dut_assertions": dut,
        "alt_selftest_assertions": alt_selftest,
        "summary": {
            "dut_total": len(dut),
            "dut_active": len(active),
            "dut_vacuous_or_uncovered": len(vacuous),
            "dut_failed": len(failed),
            "dut_without_attempts": len(no_attempt),
            "alt_selftest_total": len(alt_selftest),
            "all_total": len(recs),
        },
        "vacuous_or_uncovered": vacuous,
        "failed": failed,
    }
    os.makedirs(os.path.dirname(os.path.abspath(args.out_json)), exist_ok=True)
    with open(args.out_json, "w") as fh:
        json.dump(data, fh, indent=2, sort_keys=True)
        fh.write("\n")
    os.makedirs(os.path.dirname(os.path.abspath(args.out_md)), exist_ok=True)
    with open(args.out_md, "w") as fh:
        fh.write("# SVA Activation Evidence (EV-11 / REQ-COV-004)\n\n")
        fh.write("Generated: %s\n\n" % data["generated_at"])
        fh.write("- DUT/non-alt assertions tracked: **%d**\n" % len(dut))
        fh.write("- Alt selftest-only assertions (protocol selftest scope, excluded from DUT coverage): **%d**\n" % len(alt_selftest))
        fh.write("- Active (real_successes > 0, failures = 0): **%d**\n" % len(active))
        fh.write("- Vacuous/uncovered (real_successes = 0): **%d**\n" % len(vacuous))
        fh.write("- Failed: **%d**\n" % len(failed))
        fh.write("- Without attempts: **%d**\n\n" % len(no_attempt))
        fh.write("> Zero failures is not activation evidence; attempts and real successes are parsed from urg `asserts.txt`.\n\n")
        fh.write("| Assertion | Attempts | Real Successes | Failures | Incomplete | Status |\n")
        fh.write("|---|---:|---:|---:|---:|---|\n")
        for r in dut:
            status = "FAIL" if r["failures"] else ("ACTIVE" if r["real_successes"] > 0 else ("NO_ATTEMPT" if r["attempts"] == 0 else "VACUOUS"))
            fh.write("| `%s` | %d | %d | %d | %d | %s |\n" %
                     (r["name"], r["attempts"], r["real_successes"], r["failures"],
                      r["incomplete"], status))
        if vacuous:
            fh.write("\n## Vacuous/uncovered SVA to track\n\n")
            for r in vacuous:
                fh.write("- `%s`: attempts=%d real_successes=%d (reason/closure tracked in coverage closure plan)\n" %
                         (r["name"], r["attempts"], r["real_successes"]))
    print("[assert] DUT assertions=%d active=%d vacuous=%d failed=%d no_attempt=%d" %
          (len(dut), len(active), len(vacuous), len(failed), len(no_attempt)))
    if failed:
        return 1
    if args.strict and vacuous:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
