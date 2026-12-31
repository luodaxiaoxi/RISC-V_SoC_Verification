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

all: $(SIMV)

$(SIMV): $(TB) $(RTL_FL) $(wildcard $(PROJECT_ROOT)/04_RTL/*/*.v)
	@mkdir -p $(WORK)
	@cd $(WORK) && $(VCS) $(VCS_OPTS) \
	  -f $(RTL_FL) \
	  ../$(TB) \
	  -o simv_min -l compile.log

run: $(SIMV)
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

.PHONY: all run clean
