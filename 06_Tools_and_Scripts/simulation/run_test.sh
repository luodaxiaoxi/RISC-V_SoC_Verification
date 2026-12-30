#!/bin/bash
# ============================================================================
# Run a single UVM test
# Usage: run_test.sh <UVM_TESTNAME> [seed] [dump:0|1]
# Env: FW_DIR (firmware .pat dir), LOG_DIR, COV_CM_NAME (optional)
# ============================================================================
set -e
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PROJECT_ROOT=$(cd "$SCRIPT_DIR/../.." && pwd)
WORK=$PROJECT_ROOT/05_Verification/work
FW_DIR=${FW_DIR:-$PROJECT_ROOT/sw/build}
LOG_DIR=${LOG_DIR:-$WORK/logs}

TEST=${1:?usage: run_test.sh <UVM_TESTNAME> [seed] [dump]}
SEED=${2:-1}
DUMP=${3:-0}

mkdir -p "$LOG_DIR"
DUMP_OPT=""
if [ "$DUMP" = "1" ]; then DUMP_OPT="+DUMP"; fi

if [ ! -x "$WORK/simv_uvm" ]; then
  echo "[run_test] simv_uvm not found, running compile.sh first..."
  "$PROJECT_ROOT/06_Tools_and_Scripts/compile/compile.sh"
fi
if [ ! -f "$FW_DIR/inst.pat" ]; then
  echo "[run_test] firmware not found, building sw..."
  make -C "$PROJECT_ROOT/sw" >/dev/null
fi

LOG="$LOG_DIR/${TEST}_seed${SEED}.log"
CM_NAME=${COV_CM_NAME:-${TEST}_seed${SEED}}
CM_OPT="-cm_name ${CM_NAME}"

cd "$WORK"
./simv_uvm \
  +UVM_TESTNAME=$TEST \
  +ntb_random_seed=$SEED \
  +INST_PAT=$FW_DIR/inst.pat +DATA_PAT=$FW_DIR/data.pat \
  $DUMP_OPT $CM_OPT +UVM_NO_RELNOTES \
  -l "$LOG" > /dev/null 2>&1 || true

ERR=$(grep "UVM_ERROR :" "$LOG" 2>/dev/null | awk '{print $3}')
FAT=$(grep "UVM_FATAL :" "$LOG" 2>/dev/null | awk '{print $3}')
[ -z "$ERR" ] && ERR="NA"
[ -z "$FAT" ] && FAT="NA"

if [ "$ERR" = "0" ] && [ "$FAT" = "0" ]; then
  echo "PASS $TEST seed=$SEED"
  exit 0
else
  echo "FAIL $TEST seed=$SEED UVM_ERROR=$ERR UVM_FATAL=$FAT (log: $LOG)"
  exit 1
fi
