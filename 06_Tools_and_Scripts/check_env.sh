#!/bin/bash
# ============================================================================
# Environment / tool configuration check
# Usage: ./06_Tools_and_Scripts/check_env.sh
# Exits non-zero if a required tool or path is missing.
# ============================================================================
set -u
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PROJECT_ROOT=$(cd "$SCRIPT_DIR/.." && pwd)

# Optional local site config (never commit credentials/license files).
if [ -f "$SCRIPT_DIR/config/env.sh" ]; then
  # shellcheck disable=SC1090
  source "$SCRIPT_DIR/config/env.sh"
fi

export VCS_HOME=${VCS_HOME:-/home/synopsys/vcs-mx/O-2018.09-1}
export VCS_ARCH_OVERRIDE=${VCS_ARCH_OVERRIDE:-linux}
export TOOL_EXTENSION=${TOOL_EXTENSION:-/home/ICer/c910_toolchain/bin}
VCS=${VCS_HOME}/bin/vcs
CC=${TOOL_EXTENSION}/riscv64-unknown-elf-gcc

FAILS=0
pass() { echo "[PASS] $*"; }
fail() { echo "[FAIL] $*"; FAILS=$((FAILS + 1)); }
warn() { echo "[WARN] $*"; }

echo "=== RISC-V_SoC_Verification environment check ==="
echo "Platform: $(uname -srm)"
echo "Project : $PROJECT_ROOT"

if command -v python3 >/dev/null 2>&1; then
  PY_VER=$(python3 -c 'import sys; print("%d.%d.%d" % sys.version_info[:3])')
  if python3 -c 'import sys; sys.exit(0 if sys.version_info >= (3, 6) else 1)'; then
    pass "python3 $PY_VER"
  else
    fail "python3 $PY_VER (>= 3.6 required)"
  fi
else
  fail "python3 not found"
fi

if command -v make >/dev/null 2>&1; then
  pass "make $(make --version | head -1)"
else
  fail "make not found"
fi

if command -v flock >/dev/null 2>&1; then
  pass "flock $(command -v flock)"
else
  fail "flock not found (required for parallel run isolation)"
fi

if [ -f "$PROJECT_ROOT/06_Tools_and_Scripts/python/build_manifest.py" ]; then
  pass "build manifest helper present"
else
  fail "build manifest helper missing"
fi

if [ -x "$VCS" ]; then
  VCS_INFO=$(timeout 20 "$VCS" -ID 2>&1 || true)
  VCS_VER=$(printf '%s\n' "$VCS_INFO" | awk -F= '/Compiler version/ {gsub(/^ +| +$/, "", $2); print $2; exit}')
  if [ -n "$VCS_VER" ]; then
    pass "VCS: $VCS_VER ($VCS)"
  else
    fail "VCS executable found but version query failed: $VCS"
  fi
  if [ -x "$VCS_HOME/bin/urg" ]; then
    pass "urg found: $VCS_HOME/bin/urg"
  else
    warn "urg not found under $VCS_HOME/bin (coverage report unavailable)"
  fi
else
  fail "VCS not found/executable: $VCS (set VCS_HOME)"
fi

if [ -n "${SNPSLMD_LICENSE_FILE:-}" ] || [ -n "${LM_LICENSE_FILE:-}" ]; then
  pass "license environment variable is set (value not printed)"
else
  warn "neither SNPSLMD_LICENSE_FILE nor LM_LICENSE_FILE is set"
fi

if [ -x "$CC" ]; then
  CC_VER=$("$CC" --version 2>&1 | head -1)
  pass "RISC-V GCC wrapper: $CC_VER"
else
  fail "RISC-V GCC wrapper not executable: $CC (set TOOL_EXTENSION)"
fi

if [ -x "$PROJECT_ROOT/tools/Srec2vmem" ]; then
  pass "firmware converter tools/Srec2vmem"
else
  fail "tools/Srec2vmem missing/not executable"
fi

if [ -f "$PROJECT_ROOT/sw/Makefile" ] && [ -f "$PROJECT_ROOT/04_RTL/soc_top/soc_min.fl" ] \
   && [ -f "$PROJECT_ROOT/05_Verification/01_UVM_Environment/soc_uvm.f" ]; then
  pass "project RTL/firmware/UVM filelists present"
else
  fail "project files missing (04_RTL/soc_top/soc_min.fl, soc_uvm.f, sw/Makefile)"
fi

if [ -w "$PROJECT_ROOT" ]; then
  pass "project directory writable"
else
  fail "project directory not writable: $PROJECT_ROOT"
fi

if [ -d "$VCS_HOME" ]; then
  echo "VCS_HOME=$VCS_HOME"
else
  warn "VCS_HOME directory not found: $VCS_HOME"
fi

echo "=== check_env result: $([ "$FAILS" -eq 0 ] && echo PASS || echo FAIL) ($FAILS failures) ==="
exit $([ "$FAILS" -eq 0 ] && echo 0 || echo 1)
