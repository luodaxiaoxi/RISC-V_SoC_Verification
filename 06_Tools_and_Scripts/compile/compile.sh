#!/bin/bash
# ============================================================================
# Compile the minimal SoC + UVM verification environment with VCS
# Usage: compile.sh [clean]
# Env:   COV=1  -> enable VCS code coverage (line+cond+fsm+tgl+branch)
# ============================================================================
set -e
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PROJECT_ROOT=$(cd "$SCRIPT_DIR/../.." && pwd)
export PROJECT_ROOT
export VCS_HOME=${VCS_HOME:-/home/synopsys/vcs-mx/O-2018.09-1}
export VCS_ARCH_OVERRIDE=linux
export SNPSLMD_LICENSE_FILE=${SNPSLMD_LICENSE_FILE:-27000@localhost}
VCS=${VCS_HOME}/bin/vcs

WORK=$PROJECT_ROOT/05_Verification/work
UVM_ENV=$PROJECT_ROOT/05_Verification/01_UVM_Environment
DPI_DIR=$UVM_ENV/reference_model/dpi

if [ "$1" = "clean" ]; then
  rm -rf "$WORK"
fi
mkdir -p "$WORK"
cd "$WORK"

COV_OPTS=""
if [ "${COV:-0}" = "1" ]; then
  COV_OPTS="-cm line+cond+fsm+tgl+branch -cm_dir $WORK/simv_uvm.vdb"
fi

echo "[compile] VCS compile: $WORK/simv_uvm"
$VCS -full64 -sverilog -ntb_opts uvm-1.2 \
  -timescale=1ns/100ps \
  -debug_access -kdb -lca \
  +define+no_warning +define+TSMC_NO_WARNING \
  -top tb_top \
  -f "$UVM_ENV/soc_uvm.f" \
  "$DPI_DIR/soc_dpi_model.c" \
  -CFLAGS "-I$VCS_HOME/include -I$DPI_DIR" \
  $COV_OPTS \
  -o simv_uvm -l compile.log

echo "[compile] Done: $WORK/simv_uvm"
