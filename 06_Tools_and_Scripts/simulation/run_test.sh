#!/bin/bash
# ============================================================================
# Run a single UVM test
# Usage: run_test.sh <UVM_TESTNAME> [seed] [dump:0|1]
# Env: FW_DIR (firmware .pat dir), LOG_DIR, COV_CM_NAME (optional),
#      ENSURE_BUILD (default 1: ensure firmware + fresh build before running)
#
# PASS requires: simulator exit code 0, a fresh non-empty log from this run,
# and parse_logs.py --check passing (final UVM summary ERROR/FATAL = 0,
# Test Completion markers, scoreboard summary, no fatal/timeout).
#
# Every run gets an isolated workspace under 05_Verification/work/runs/<run_id>/
# with a copy of the log and result.json (exact command, build/firmware hashes,
# seed, exit code). A per test/seed lock protects the canonical legacy log path;
# a concurrent duplicate run falls back to a unique log/cm_name so artifacts
# never overwrite each other.
# ============================================================================
set -e
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PROJECT_ROOT=$(cd "$SCRIPT_DIR/../.." && pwd)
WORK=$PROJECT_ROOT/05_Verification/work
FW_DIR=${FW_DIR:-$PROJECT_ROOT/sw/build}
LOG_DIR=${LOG_DIR:-$WORK/logs}
PARSE_LOGS="$PROJECT_ROOT/06_Tools_and_Scripts/python/parse_logs.py"
RUN_RESULT="$PROJECT_ROOT/06_Tools_and_Scripts/python/run_result.py"
COMPILE_SH="$PROJECT_ROOT/06_Tools_and_Scripts/compile/compile.sh"

TEST=${1:?usage: run_test.sh <UVM_TESTNAME> [seed] [dump]}
SEED=${2:-1}
DUMP=${3:-0}

mkdir -p "$LOG_DIR" "$WORK/locks" "$WORK/runs"
LOG_DIR=$(cd "$LOG_DIR" && pwd)

RUN_TS=$(date -u +%Y%m%dT%H%M%SZ)
RUN_ID=${SOC_RUN_ID:-${TEST}_seed${SEED}_${RUN_TS}_$$_${RANDOM}}
RUN_DIR="$WORK/runs/$RUN_ID"
mkdir -p "$RUN_DIR"
GIT_COMMIT=$(cd "$PROJECT_ROOT" && git rev-parse HEAD 2>/dev/null || echo unknown)
GIT_DIRTY=0
if [ "$GIT_COMMIT" != "unknown" ] && [ -n "$(cd "$PROJECT_ROOT" && git status --porcelain 2>/dev/null)" ]; then
  GIT_DIRTY=1
fi

LOCK_FILE="$WORK/locks/${TEST}_seed${SEED}.lock"
exec 9>"$LOCK_FILE"
if flock -n 9; then
  LOG="$LOG_DIR/${TEST}_seed${SEED}.log"
  CM_NAME="${COV_CM_NAME:-${TEST}_seed${SEED}}"
else
  LOG="$LOG_DIR/${TEST}_seed${SEED}__${RUN_ID}.log"
  CM_NAME="${COV_CM_NAME:-${TEST}_seed${SEED}__${RUN_ID}}"
fi
# Never allow a stale log from an earlier run to be mistaken for this run.
rm -f "$LOG"

ENSURE_BUILD=${ENSURE_BUILD:-1}
if [ "$ENSURE_BUILD" = "1" ]; then
  if ! COMPILE_OUT=$("$COMPILE_SH" 2>&1); then
    echo "$COMPILE_OUT" >&2
    echo "FAIL $TEST seed=$SEED build_failed (log: $LOG)"
    exit 1
  fi
fi

CM_OPTS=(-cm_name "$CM_NAME")
DUMP_ARGS=()
if [ "$DUMP" = "1" ]; then DUMP_ARGS=(+DUMP); fi

SIM_LOG="$RUN_DIR/${TEST}_seed${SEED}.log"
CMD=(./simv_uvm
  "+UVM_TESTNAME=$TEST"
  "+ntb_random_seed=$SEED"
  "+INST_PAT=$FW_DIR/inst.pat"
  "+DATA_PAT=$FW_DIR/data.pat"
  "${DUMP_ARGS[@]}"
  "${CM_OPTS[@]}"
  +UVM_NO_RELNOTES)
if [ -n "${SW_TEST_ID:-}" ]; then CMD+=("+SW_TEST_ID=$SW_TEST_ID"); fi
if [ -n "${SW_SCENARIO:-}" ]; then CMD+=("+SW_SCENARIO=$SW_SCENARIO"); fi
if [ -n "${SW_SEED:-}" ]; then CMD+=("+SW_SEED=$SW_SEED"); fi

START_TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)
START_EPOCH=$(date +%s)
SIM_TIMEOUT_SEC=${SIM_TIMEOUT_SEC:-300}
cd "$WORK"
set +e
if command -v timeout >/dev/null 2>&1; then
  timeout -k 5s "${SIM_TIMEOUT_SEC}s" "${CMD[@]}" -l "$SIM_LOG" > /dev/null 2>&1
else
  "${CMD[@]}" -l "$SIM_LOG" > /dev/null 2>&1
fi
SIM_RC=$?
set -e
END_TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)
END_EPOCH=$(date +%s)
ELAPSED=$((END_EPOCH - START_EPOCH))

# Preserve a per-run log and publish the legacy/canonical path if one was produced.
if [ -f "$SIM_LOG" ]; then
  cp -f "$SIM_LOG" "$LOG"
fi

# EV-11: snapshot this run's coverage testdata into the isolated run workspace
# so merge/reporting never depends on accumulated global VDB contents.
CM_TESTDATA="$WORK/simv_uvm.vdb/snps/coverage/db/testdata/$CM_NAME"
RUN_COV_SNAPSHOT=""
if [ -d "$CM_TESTDATA" ]; then
  RUN_COV_SNAPSHOT="$RUN_DIR/coverage_testdata"
  rm -rf "$RUN_COV_SNAPSHOT"
  mkdir -p "$RUN_COV_SNAPSHOT"
  cp -rf "$CM_TESTDATA/." "$RUN_COV_SNAPSHOT/"
fi

RESULT_CMD_ARGS=()
for arg in "${CMD[@]}" -l "$SIM_LOG"; do
  RESULT_CMD_ARGS+=("--cmd-arg=$arg")
done
python3 "$RUN_RESULT" write \
  --output "$RUN_DIR/result.json" \
  --run-id "$RUN_ID" \
  --test "$TEST" \
  --seed "$SEED" \
  --log "$SIM_LOG" \
  --sim-exit-code "$SIM_RC" \
  --start "$START_TS" --end "$END_TS" --elapsed-sec "$ELAPSED" \
  --build-manifest "$WORK/build_manifest.json" \
  --firmware-manifest "$FW_DIR/firmware_manifest.json" \
  --fw-dir "$FW_DIR" \
  --cm-name "$CM_NAME" \
  --coverage-vdb "$WORK/simv_uvm.vdb" \
  --coverage-snapshot "$RUN_COV_SNAPSHOT" \
  --scope "${TEST_SCOPE:-unknown}" \
  --coverage-eligible "${TEST_COVERAGE_ELIGIBLE:-0}" \
  --git-commit "$GIT_COMMIT" --git-dirty "$GIT_DIRTY" \
  "${RESULT_CMD_ARGS[@]}"
cp -f "$RUN_DIR/result.json" "${LOG%.log}.result.json"

if [ "$SIM_RC" -ne 0 ]; then
  echo "FAIL $TEST seed=$SEED simulator_exit=$SIM_RC (log: $LOG)"
  exit 1
fi
if [ ! -s "$SIM_LOG" ]; then
  echo "FAIL $TEST seed=$SEED log_missing_or_empty (log: $LOG)"
  exit 1
fi
if ! python3 "$PARSE_LOGS" --check "$SIM_LOG"; then
  echo "FAIL $TEST seed=$SEED (log: $LOG)"
  exit 1
fi
exit 0
