#!/bin/bash
# ============================================================================
# Generate coverage report from eligible per-run snapshots (EV-11)
# Usage: gen_coverage_report.sh [coverage_merge.py args...]
# ============================================================================
set -e
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PROJECT_ROOT=$(cd "$SCRIPT_DIR/../.." && pwd)
export VCS_HOME=${VCS_HOME:-/home/synopsys/vcs-mx/O-2018.09-1}
export PATH=$VCS_HOME/bin:$PATH
python3 "$SCRIPT_DIR/merge_coverage.py" --project-root "$PROJECT_ROOT" "$@"
OUT_DIR=$PROJECT_ROOT/05_Verification/05_Coverage/coverage_report
if [ -f "$OUT_DIR/asserts.txt" ]; then
  python3 "$SCRIPT_DIR/extract_assertion_activation.py" \
    --report-dir "$OUT_DIR" \
    --out-json "$PROJECT_ROOT/05_Verification/05_Coverage/assertion_activation.json" \
    --out-md "$PROJECT_ROOT/05_Verification/05_Coverage/assertion_activation.md"
fi
