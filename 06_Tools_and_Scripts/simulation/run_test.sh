#!/bin/bash
# ============================================================================
# Run a single UVM test
# Usage: run_test.sh <UVM_TESTNAME> [seed] [dump:0|1]
# Env: FW_DIR (firmware .pat dir), LOG_DIR, COV_CM_NAME (optional)
#
# PASS requires: simulator exit code 0, a fresh non-empty log from this run,
# and parse_logs.py --check passing (final UVM summary ERROR/FATAL = 0,
# Test Completion markers, scoreboard summary, no fatal/timeout).
# ============================================================================
set -e
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PROJECT_ROOT=$(cd "$SCRIPT_DIR/../.." && pwd)
WORK=$PROJECT_ROOT/05_Verification/work
FW_DIR=${FW_DIR:-$PROJECT_ROOT/sw/build}
LOG_DIR=${LOG_DIR:-$WORK/logs}
PARSE_LOGS="$PROJECT_ROOT/06_Tools_and_Scripts/python/parse_logs.py"

TEST=${1:?usage: run_test.sh <UVM_TESTNAME> [seed] [dump]}
SEED=${2:-1}
DUMP=${3:-0}

mkdir -p "$LOG_DIR"
LOG_DIR=$(cd "$LOG_DIR" && pwd)
DUMP_OPT=""
if [ "$DUMP" = "1" ]; then DUMP_OPT="+DUMP"; fi

LOG="$LOG_DIR/${TEST}_seed${SEED}.log"
# Never allow a stale log from an earlier run to be mistaken for this run.
rm -f "$LOG"

if [ ! -x "$WORK/simv_uvm" ]; then
  echo "[run_test] simv_uvm not found, running compile.sh first..."
  "$PROJECT_ROOT/06_Tools_and_Scripts/compile/compile.sh"
fi
if [ ! -f "$FW_DIR/inst.pat" ]; then
  echo "[run_test] firmware not found, building sw..."
  make -C "$PROJECT_ROOT/sw" >/dev/null
fi

CM_NAME=${COV_CM_NAME:-${TEST}_seed${SEED}}
CM_OPT="-cm_name ${CM_NAME}"

cd "$WORK"
set +e
./simv_uvm \
  +UVM_TESTNAME=$TEST \
  +ntb_random_seed=$SEED \
  +INST_PAT=$FW_DIR/inst.pat +DATA_PAT=$FW_DIR/data.pat \
  $DUMP_OPT $CM_OPT +UVM_NO_RELNOTES \
  -l "$LOG" > /dev/null 2>&1
SIM_RC=$?
set -e

if [ "$SIM_RC" -ne 0 ]; then
  echo "FAIL $TEST seed=$SEED simulator_exit=$SIM_RC (log: $LOG)"
  exit 1
fi
if [ ! -s "$LOG" ]; then
  echo "FAIL $TEST seed=$SEED log_missing_or_empty (log: $LOG)"
  exit 1
fi
if ! python3 "$PARSE_LOGS" --check "$LOG"; then
  echo "FAIL $TEST seed=$SEED (log: $LOG)"
  exit 1
fi
exit 0
