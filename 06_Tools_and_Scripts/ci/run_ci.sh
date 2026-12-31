#!/bin/bash
# ============================================================================
# Layered CI entry (EV-12)
# Usage: run_ci.sh [stage]
#   tooling  : parser/manifest/build fixtures + static checks (no VCS)
#   smoke    : check_env + compile + env_selftest + ip_directed + soc_smoke
#   directed : check_env + compile + soc_directed
#   nightly  : check_env + compile + nightly_random multi-seed + coverage merge
#   all      : tooling + smoke + directed + nightly
# ============================================================================
set -e
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PROJECT_ROOT=$(cd "$SCRIPT_DIR/../.." && pwd)
REG=$PROJECT_ROOT/06_Tools_and_Scripts/regression/regress.py
STAGE=${1:-all}
TS=$(date -u +%Y%m%dT%H%M%SZ)
OUT=$PROJECT_ROOT/07_Regression_Result/ci_${STAGE}_${TS}
mkdir -p "$OUT"

run_stage() {
  local name=$1; shift
  echo "=== CI stage: $name ===" | tee -a "$OUT/ci.log"
  "$@" >> "$OUT/ci.log" 2>&1 || {
    rc=$?
    echo "CI STAGE FAILED: $name (exit $rc; log $OUT/ci.log)" >&2
    tail -40 "$OUT/ci.log" >&2 || true
    exit "$rc"
  }
}

case "$STAGE" in
  tooling)
    run_stage tooling_selftest python3 "$REG" --suite tooling_selftest --no-compile
    ;;
  smoke)
    run_stage check_env "$PROJECT_ROOT/06_Tools_and_Scripts/check_env.sh"
    run_stage env_selftest python3 "$REG" --suite env_selftest
    run_stage ip_directed python3 "$REG" --suite ip_directed --no-compile
    run_stage soc_smoke python3 "$REG" --suite soc_smoke --no-compile
    ;;
  directed)
    run_stage check_env "$PROJECT_ROOT/06_Tools_and_Scripts/check_env.sh"
    run_stage soc_directed python3 "$REG" --suite soc_directed
    ;;
  nightly)
    run_stage check_env "$PROJECT_ROOT/06_Tools_and_Scripts/check_env.sh"
    run_stage nightly_random python3 "$REG" --suite nightly_random --seeds 1,2,3
    run_stage coverage "$PROJECT_ROOT/06_Tools_and_Scripts/coverage/gen_coverage_report.sh"
    ;;
  all)
    run_stage tooling_selftest python3 "$REG" --suite tooling_selftest --no-compile
    run_stage check_env "$PROJECT_ROOT/06_Tools_and_Scripts/check_env.sh"
    run_stage env_selftest python3 "$REG" --suite env_selftest
    run_stage ip_directed python3 "$REG" --suite ip_directed --no-compile
    run_stage soc_smoke python3 "$REG" --suite soc_smoke --no-compile
    run_stage soc_directed python3 "$REG" --suite soc_directed --no-compile
    run_stage nightly_random python3 "$REG" --suite nightly_random --seeds 1,2,3 --no-compile
    run_stage coverage "$PROJECT_ROOT/06_Tools_and_Scripts/coverage/gen_coverage_report.sh"
    ;;
  *)
    echo "usage: run_ci.sh [tooling|smoke|directed|nightly|all]" >&2
    exit 2
    ;;
esac
echo "CI STAGE PASS: $STAGE (log: $OUT/ci.log)"
