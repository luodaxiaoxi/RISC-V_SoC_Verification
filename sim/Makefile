# Simulator build / run for the minimal SoC (VCS-MX)
PROJECT_ROOT ?= $(abspath ..)
VCS_HOME     ?= /home/synopsys/vcs-mx/O-2018.09-1
export PROJECT_ROOT
export VCS_HOME
export VCS_ARCH_OVERRIDE = linux
export SNPSLMD_LICENSE_FILE ?= 27000@localhost
VCS := $(VCS_HOME)/bin/vcs

WORK := work
SIMV := $(WORK)/simv_min
TB   := tb_min.v
RTL_FL := $(PROJECT_ROOT)/04_RTL/soc_top/soc_min.fl
BUILD_PY := $(PROJECT_ROOT)/06_Tools_and_Scripts/python/build_manifest.py
MANIFEST := $(WORK)/build_manifest.json

DUMP ?= off
ifeq ($(DUMP), on)
  RUN_DUMP := +DUMP
else
  RUN_DUMP :=
endif

VCS_OPTS := -full64 -sverilog -timescale=1ns/100ps \
            +define+no_warning +define+TSMC_NO_WARNING \
            -debug_access -kdb -lca

FW_DIR ?= $(PROJECT_ROOT)/sw/build

MANIFEST_BASE := --project-root "$(PROJECT_ROOT)" --work-dir "$(WORK)" \
                 --filelist "$(RTL_FL)" --source "$(abspath $(TB))" \
                 --vcs "$(VCS)" --vcs-args-string "$(VCS_OPTS)" \
                 --cov 0 --firmware-dir "$(FW_DIR)" --manifest "$(MANIFEST)" \
                 --simv-name simv_min

all: $(SIMV)

fw:
	@$(MAKE) -C $(PROJECT_ROOT)/sw --no-print-directory

# Always ask the manifest checker; compile only when inputs/options/tool/fw changed.
.PHONY: FORCE
FORCE:

$(SIMV): FORCE $(TB) $(RTL_FL)
	@mkdir -p $(WORK)
	@if python3 $(BUILD_PY) build-check $(MANIFEST_BASE) >/dev/null 2>&1; then \
	  echo "[sim] simv_min is up to date"; \
	else \
	  echo "[sim] building simv_min..."; \
	  rm -f "$(MANIFEST)" "$(SIMV)" "$(WORK)/simv_min.daidir/.vcs.timestamp"; \
	  ( cd $(WORK) && $(VCS) $(VCS_OPTS) -f "$(RTL_FL)" "../$(TB)" \
	      -o simv_min -l compile.log ) || \
	    { rm -f "$(MANIFEST)" "$(SIMV)" "$(WORK)/simv_min.daidir/.vcs.timestamp"; echo "[sim] compile FAILED" >&2; exit 1; }; \
	  [ -x "$(SIMV)" ] || \
	    { rm -f "$(MANIFEST)" "$(SIMV)" "$(WORK)/simv_min.daidir/.vcs.timestamp"; echo "[sim] simv_min missing" >&2; exit 1; }; \
	  python3 $(BUILD_PY) build-write $(MANIFEST_BASE) >/dev/null || \
	    { rm -f "$(MANIFEST)" "$(SIMV)" "$(WORK)/simv_min.daidir/.vcs.timestamp"; echo "[sim] manifest write FAILED" >&2; exit 1; }; \
	fi

run: fw $(SIMV)
	@rm -f $(WORK)/run_case.report $(WORK)/run.log
	@cd $(WORK) && ./simv_min \
	  +INST_PAT=$(FW_DIR)/inst.pat +DATA_PAT=$(FW_DIR)/data.pat \
	  $(RUN_DUMP) -l run.log; rc=$$?; \
	  if [ $$rc -ne 0 ]; then \
	    echo "[FAIL] simv_min exited with code $$rc"; exit 1; \
	  fi; \
	  if [ ! -s run_case.report ]; then \
	    echo "[FAIL] run_case.report missing or empty"; exit 1; \
	  fi; \
	  report=$$(cat run_case.report); \
	  echo "--- run_case.report: $$report ---"; \
	  if [ "$$report" != "TEST PASS" ]; then \
	    echo "[FAIL] minimal SoC test failed"; exit 1; \
	  fi; \
	  echo "[PASS] minimal SoC test passed"

clean:
	rm -rf $(WORK)

.PHONY: all fw run clean
