#!/bin/bash
# ============================================================================
# Compile the minimal SoC + UVM verification environment with VCS
#
# Usage: compile.sh [ensure|force|clean|check]
#   ensure (default): ensure firmware + rebuild only if build manifest is stale
#   force           : force recompile
#   clean           : remove work dir, then recompile
#   check           : exit 0 only if an up-to-date build exists
# Env:   COV=1  -> enable VCS code coverage (line+cond+fsm+tgl+branch)
# ============================================================================
set -e
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PROJECT_ROOT=$(cd "$SCRIPT_DIR/../.." && pwd)
export PROJECT_ROOT
export VCS_HOME=${VCS_HOME:-/home/synopsys/vcs-mx/O-2018.09-1}
export VCS_ARCH_OVERRIDE=${VCS_ARCH_OVERRIDE:-linux}
export SNPSLMD_LICENSE_FILE=${SNPSLMD_LICENSE_FILE:-27000@localhost}
VCS=${VCS_HOME}/bin/vcs
BUILD_PY="$PROJECT_ROOT/06_Tools_and_Scripts/python/build_manifest.py"

MODE=${1:-ensure}
case "$MODE" in
  ensure|force|clean|check) ;;
  *)
    echo "usage: compile.sh [ensure|force|clean|check]" >&2
    exit 2
    ;;
esac

WORK=$PROJECT_ROOT/05_Verification/work
UVM_ENV=$PROJECT_ROOT/05_Verification/01_UVM_Environment
DPI_DIR=$UVM_ENV/reference_model/dpi
FW_DIR=${FW_DIR:-$PROJECT_ROOT/sw/build}
BUILD_MANIFEST=$WORK/build_manifest.json

if [ "$MODE" = "clean" ]; then
  rm -rf "$WORK"
fi
mkdir -p "$WORK"

COV_VAL=${COV:-0}
# In ensure/check mode, preserve the coverage mode of an existing build when
# COV was not explicitly set (so run_test.sh does not rebuild a COV=1 build).
if [ -z "${COV+x}" ] && [ "$MODE" != "clean" ] && [ -f "$BUILD_MANIFEST" ]; then
  PREV_COV=$(python3 - "$BUILD_MANIFEST" <<'PY' 2>/dev/null || echo 0
import json, sys
print(int(json.load(open(sys.argv[1])).get("cov", 0)))
PY
)
  COV_VAL=$PREV_COV
fi
COV_OPTS=()
if [ "$COV_VAL" = "1" ]; then
  COV_OPTS=(-cm line+cond+fsm+tgl+branch+assert -cm_dir "$WORK/simv_uvm.vdb")
fi

# Compilation-semantics options included in the build manifest hash.
VCS_SEMANTIC_ARGS=(
  -full64 -sverilog -ntb_opts uvm-1.2
  -timescale=1ns/100ps
  -debug_access -kdb -lca
  +define+no_warning +define+TSMC_NO_WARNING
  -top tb_top
  -f "$UVM_ENV/soc_uvm.f"
  "$DPI_DIR/soc_dpi_model.c"
  -CFLAGS "-I$VCS_HOME/include -I$DPI_DIR"
)

MANIFEST_ARGS=(
  --project-root "$PROJECT_ROOT"
  --work-dir "$WORK"
  --filelist "$UVM_ENV/soc_uvm.f"
  --vcs "$VCS"
  --cov "$COV_VAL"
  --firmware-dir "$FW_DIR"
  --manifest "$BUILD_MANIFEST"
)
for arg in "${VCS_SEMANTIC_ARGS[@]}" "${COV_OPTS[@]}"; do
  MANIFEST_ARGS+=("--vcs-arg=$arg")
done

ensure_firmware() {
  if [ "$FW_DIR" = "$PROJECT_ROOT/sw/build" ]; then
    make -C "$PROJECT_ROOT/sw" --no-print-directory
    if ! python3 "$BUILD_PY" fw-check \
        --project-root "$PROJECT_ROOT" --build-dir "$FW_DIR" >/dev/null; then
      echo "[compile] ERROR: firmware manifest check failed" >&2
      exit 1
    fi
  else
    if [ ! -s "$FW_DIR/inst.pat" ] || [ ! -s "$FW_DIR/data.pat" ]; then
      echo "[compile] ERROR: custom FW_DIR missing inst.pat/data.pat: $FW_DIR" >&2
      exit 1
    fi
  fi
}

check_build() {
  python3 "$BUILD_PY" build-check "${MANIFEST_ARGS[@]}"
}

do_compile() {
  # Remove any previous success marker before compiling so a failed compile
  # can never leave a reusable "up to date" state. Also drop the VCS
  # incremental timestamp so VCS actually relinks when simv_uvm was removed.
  rm -f "$BUILD_MANIFEST" "$WORK/simv_uvm" \
        "$WORK/simv_uvm.daidir/.vcs.timestamp"
  echo "[compile] VCS compile: $WORK/simv_uvm"
  cd "$WORK"
  set +e
  "$VCS" "${VCS_SEMANTIC_ARGS[@]}" "${COV_OPTS[@]}" \
    -o simv_uvm -l compile.log
  RC=$?
  set -e
  if [ "$RC" -ne 0 ] || [ ! -x "$WORK/simv_uvm" ]; then
    rm -f "$BUILD_MANIFEST" "$WORK/simv_uvm" \
          "$WORK/simv_uvm.daidir/.vcs.timestamp"
    echo "[compile] FAILED (vcs exit=$RC); no build manifest recorded" >&2
    exit 1
  fi
  if ! python3 "$BUILD_PY" build-write "${MANIFEST_ARGS[@]}" \
      > "$WORK/.build_id.tmp"; then
    rm -f "$BUILD_MANIFEST" "$WORK/simv_uvm" \
          "$WORK/simv_uvm.daidir/.vcs.timestamp" "$WORK/.build_id.tmp"
    echo "[compile] FAILED: could not write build manifest" >&2
    exit 1
  fi
  BUILD_ID=$(cat "$WORK/.build_id.tmp")
  rm -f "$WORK/.build_id.tmp"
  echo "[compile] Done: $WORK/simv_uvm (build_id=$BUILD_ID)"
}

case "$MODE" in
  check)
    check_build
    exit $?
    ;;
  ensure)
    ensure_firmware
    if CHECK_OUT=$(check_build 2>&1); then
      echo "[compile] Build is up to date ($CHECK_OUT)"
      exit 0
    fi
    echo "$CHECK_OUT"
    do_compile
    ;;
  force)
    ensure_firmware
    do_compile
    ;;
  clean)
    ensure_firmware
    do_compile
    ;;
esac
