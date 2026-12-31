#!/bin/bash
# ============================================================================
# SpyGlass RTL lint (one-click)
#
# Usage:
#   ./06_Tools_and_Scripts/lint/lint.sh      (or: make lint)
#
# Env overrides:
#   TOP              top module         (default: soc_top)
#   FL               RTL filelist       (default: 04_RTL/soc_top/soc_min.fl)
#   OUT              report directory   (default: 08_Analysis_and_Signoff/01_Lint_Report)
#   WORK             scratch/work dir   (default: ${TMPDIR:-/tmp}/sg_lint)
#   LINT_LARGE_BUS=1 set_option handle_large_bus yes (W123 on big RAM signals)
#   SG_SHELL         sg_shell binary    (default: from PATH / SPYGLASS_HOME)
#
# Flow:
#   1. expand VCS-style filelist (-f / +incdir+ / ${PROJECT_ROOT}) into
#      absolute paths (SpyGlass read_file cannot parse VCS .fl directly)
#   2. run sg_shell with goal lint/lint_rtl, top = $TOP
#   3. write moresimple report to $OUT/lint_rtl.rpt, log to $WORK/sg_lint.log
#
# Exit codes:
#   0  lint completed, 0 Fatal / 0 Error
#   2  lint completed, but Fatal/Error reported (see report)
#   1  setup/tool failure (no valid report produced)
# ============================================================================
set -euo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PROJECT_ROOT=$(cd "$SCRIPT_DIR/../.." && pwd)
export PROJECT_ROOT

TOP=${TOP:-soc_top}
FL=${FL:-$PROJECT_ROOT/04_RTL/soc_top/soc_min.fl}
OUT=${OUT:-$PROJECT_ROOT/08_Analysis_and_Signoff/01_Lint_Report}
WORK=${WORK:-${TMPDIR:-/tmp}/sg_lint}
case "$FL" in /*) ;; *) FL="$PROJECT_ROOT/$FL" ;; esac
case "$OUT" in /*) ;; *) OUT="$PROJECT_ROOT/$OUT" ;; esac
REPORT=$OUT/lint_rtl.rpt
LOG=$WORK/sg_lint.log

if [ ! -f "$FL" ]; then
  echo "[lint] ERROR: filelist not found: $FL" >&2
  exit 1
fi

SG_SHELL=${SG_SHELL:-}
if [ -z "$SG_SHELL" ]; then
  SG_SHELL=$(command -v sg_shell 2>/dev/null || true)
fi
if [ -z "$SG_SHELL" ] && [ -n "${SPYGLASS_HOME:-}" ]; then
  for c in "$SPYGLASS_HOME/bin/sg_shell" "$SPYGLASS_HOME/SPYGLASS_HOME/bin/sg_shell"; do
    if [ -x "$c" ]; then SG_SHELL=$c; break; fi
  done
fi
if [ -z "$SG_SHELL" ] || [ ! -x "$SG_SHELL" ]; then
  echo "[lint] ERROR: sg_shell not found (set SG_SHELL or SPYGLASS_HOME)" >&2
  exit 1
fi

mkdir -p "$WORK" "$OUT"
rm -f "$REPORT"

echo "[lint] Tool         : $SG_SHELL"
echo "[lint] RTL filelist : $FL"
echo "[lint] Top module   : $TOP"
echo "[lint] Report       : $REPORT"
echo "[lint] Work dir     : $WORK"

# 1) Expand VCS-style filelist -> SpyGlass TCL (read_file -type verilog {...})
python3 -I - "$PROJECT_ROOT" "$FL" > "$WORK/read_files.tcl" <<'PY'
import os, re, sys

root = sys.argv[1]
os.environ.setdefault("PROJECT_ROOT", root)
incdirs, files, seen = [], [], set()

def expand(s):
    return re.sub(r"\$\{(\w+)\}|\$(\w+)",
                  lambda m: os.environ.get(m.group(1) or m.group(2), m.group(0)), s)

def parse(path):
    path = os.path.realpath(path)
    if path in seen:
        return
    seen.add(path)
    for raw in open(path, errors="ignore"):
        line = raw.split("//")[0].strip()
        if not line:
            continue
        line = expand(line)
        if line.startswith("+incdir+"):
            incdirs.extend(d for d in line[len("+incdir+"):].split("+") if d)
        elif line.startswith("-f "):
            parse(line[3:].strip())
        elif line[0] not in "+-":
            files.append(os.path.normpath(line))

parse(sys.argv[2])
missing = [f for f in files if not os.path.exists(f)]
if missing:
    sys.exit("[flatten] missing %d file(s), e.g. %s" % (len(missing), missing[0]))
print("set_option incdir {" + " ".join(dict.fromkeys(incdirs)) + "}")
print("set_option define {no_warning TSMC_NO_WARNING}")
print("read_file -type verilog {")
for f in files:
    print("  " + f)
print("}")
print("[lint] Expanded %d files, %d incdirs" % (len(files), len(incdirs)), file=sys.stderr)
PY

# 2) Build SpyGlass TCL
{
  echo "new_project $WORK/soc.prj -force"
  echo "set_option enableSV yes"
  echo "set_option top $TOP"
  cat "$WORK/read_files.tcl"
  if [ "${LINT_LARGE_BUS:-0}" = "1" ]; then
    echo "set_option handle_large_bus yes"
  fi
  echo "current_goal lint/lint_rtl -top $TOP"
  echo "run_goal"
  echo "write_report moresimple > $REPORT"
  echo "exit -force"
} > "$WORK/lint.tcl"

# 3) Run SpyGlass (retry once if it dies on an internal assertion - seen with 2018.09)
ATTEMPT=1
while :; do
  echo "[lint] Running SpyGlass (full SoC takes ~3 min, attempt $ATTEMPT)..."
  cd "$WORK"
  set +e
  "$SG_SHELL" -tcl "$WORK/lint.tcl" > "$LOG" 2>&1
  RC=$?
  set -e
  if [ -s "$REPORT" ] && grep -q "Reported Messages:" "$LOG"; then
    break
  fi
  if [ "$ATTEMPT" -eq 1 ] && grep -qE "SG_ASSERT_FATAL|Terminated abnormally" "$LOG"; then
    echo "[lint] WARNING: SpyGlass terminated abnormally (internal assertion); retrying once..." >&2
    rm -f "$REPORT"
    ATTEMPT=2
    continue
  fi
  echo "[lint] ERROR: no valid report generated (sg_shell exit=$RC); see $LOG" >&2
  tail -20 "$LOG" >&2 || true
  exit 1
done

SUMMARY=$(grep "Reported Messages:" "$LOG" | tail -1 || true)
if [ -z "$SUMMARY" ]; then
  echo "[lint] ERROR: goal summary not found in $LOG; report: $REPORT" >&2
  exit 1
fi
F=$(echo "$SUMMARY" | sed -E 's/.* ([0-9]+) Fatals.*/\1/')
E=$(echo "$SUMMARY" | sed -E 's/.* Fatals, *([0-9]+) Errors.*/\1/')
W=$(echo "$SUMMARY" | sed -E 's/.* Errors, *([0-9]+) Warnings.*/\1/')
I=$(echo "$SUMMARY" | sed -E 's/.* Warnings, *([0-9]+) Infos.*/\1/')

echo "[lint] Result: $F Fatal, $E Error, $W Warning, $I Info"
echo "[lint] Report: $REPORT"
echo "[lint] Log   : $LOG"
if [ "$F" -gt 0 ] || [ "$E" -gt 0 ]; then
  echo "[lint] Status: NOT CLEAN (fix/waive Fatal/Error before signoff)"
  exit 2
fi
echo "[lint] Status: CLEAN"
exit 0
