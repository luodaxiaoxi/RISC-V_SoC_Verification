#!/bin/bash
# ============================================================================
# Lint entry script (placeholder)
# This machine has SpyGlass 2018.09 installed under /home/synopsys/spyglass.
# A real SpyGlass flow needs a project (.prj/.sgdc) and goal setup; the
# skeleton below shows the intended invocation on 04_RTL/soc_top/soc_min.fl.
# ============================================================================
SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PROJECT_ROOT=$(cd "$SCRIPT_DIR/../.." && pwd)

SPYGLASS_HOME=${SPYGLASS_HOME:-/home/synopsys/spyglass/SPYGLASS2018.09-1}
OUT=$PROJECT_ROOT/08_Analysis_and_Signoff/01_Lint_Report

cat <<EOF
[Lint] RTL filelist : $PROJECT_ROOT/04_RTL/soc_top/soc_min.fl
[Lint] Output dir   : $OUT
[Lint] SpyGlass     : $SPYGLASS_HOME

Typical SpyGlass flow (to be completed with a goal/project file):
  sg_shell -tcl > $OUT/lint.tcl <<'TCL'
  new_project $OUT/soc_lint.prj -force
  read_file -type verilog $PROJECT_ROOT/04_RTL/soc_top/soc_min.fl
  set_option enableSV yes
  current_goal lint/lint_rtl -top soc_top
  run_goal
  write_report moresimple > $OUT/lint_rtl.rpt
  TCL
EOF

if [ -x "$SPYGLASS_HOME/SPYGLASS_HOME/bin/sg_shell" ]; then
  echo "[Lint] sg_shell found: $SPYGLASS_HOME/SPYGLASS_HOME/bin/sg_shell"
else
  echo "[Lint] sg_shell not found in SPYGLASS_HOME; adjust SPYGLASS_HOME / install path."
  echo "[Lint] Alternative: use 'vcs +lint=all' / Verilator --lint-only for a quick lint."
fi
exit 0
