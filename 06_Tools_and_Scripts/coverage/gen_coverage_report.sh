#!/bin/bash
# ============================================================================
# Generate functional coverage report from VCS simv_uvm.vdb using urg
# Usage: gen_coverage_report.sh
# ============================================================================
set -e
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PROJECT_ROOT=$(cd "$SCRIPT_DIR/../.." && pwd)
export VCS_HOME=${VCS_HOME:-/home/synopsys/vcs-mx/O-2018.09-1}
export PATH=$VCS_HOME/bin:$PATH

WORK=$PROJECT_ROOT/05_Verification/work
VDB=$WORK/simv_uvm.vdb
OUT_DIR=$PROJECT_ROOT/05_Verification/05_Coverage/coverage_report

if [ ! -d "$VDB" ]; then
  echo "No coverage database $VDB (run compile.sh + simulation first)"
  exit 1
fi
mkdir -p "$OUT_DIR"
urg -dir "$VDB" -report "$OUT_DIR" > "$WORK/urg.log" 2>&1
echo "[coverage] report generated: $OUT_DIR/dashboard.html"
python3 - "$OUT_DIR" <<'PY'
import re, html, sys, os
out = sys.argv[1]
s = open(os.path.join(out, "dashboard.html"), errors="ignore").read()
t = html.unescape(re.sub(r"\s+", " ", re.sub(r"<[^>]+>", " ", s)))
m = re.search(r"Number of tests:\s*(\d+)\s+Total Coverage Summary\s+SCORE\s+GROUP\s+([0-9.]+)", t)
txt = (m.group(0) if m else t[:200]) + "\n"
open(os.path.join(out, "summary.txt"), "w").write(txt)
print("[coverage]", txt.strip())
PY
