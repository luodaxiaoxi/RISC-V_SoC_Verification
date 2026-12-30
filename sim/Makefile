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
	@cd $(WORK) && ./simv_min \
	  +INST_PAT=$(FW_DIR)/inst.pat +DATA_PAT=$(FW_DIR)/data.pat \
	  $(RUN_DUMP) -l run.log
	@echo "--- run_case.report: $$(cat $(WORK)/run_case.report 2>/dev/null) ---"

clean:
	rm -rf $(WORK)

.PHONY: all run clean
