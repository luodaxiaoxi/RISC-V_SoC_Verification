# Top-level Makefile for RISC-V_SoC_Verification (minimal C910 SoC)
PROJECT_ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST))))
export PROJECT_ROOT

VCS_HOME ?= /home/synopsys/vcs-mx/O-2018.09-1
export VCS_HOME
export VCS_ARCH_OVERRIDE = linux
export SNPSLMD_LICENSE_FILE ?= 27000@localhost

TOOL_EXTENSION ?= /home/ICer/c910_toolchain/bin
export TOOL_EXTENSION

DUMP ?= off

TEST  ?= soc_smoke_test
SEED  ?= 1
SUITE ?= soc
SEEDS ?= 1

.PHONY: fw rtl run clean uvm_compile uvm_run regress cov

# 1) build firmware (C + crt0) -> sw/build/inst.pat, data.pat
fw:
	$(MAKE) -C sw

# 2) compile RTL + testbench with VCS
rtl:
	$(MAKE) -C sim

# 3) build firmware + compile + run simulation
run: fw rtl
	$(MAKE) -C sim run DUMP=$(DUMP)

clean:
	$(MAKE) -C sw clean
	$(MAKE) -C sim clean

# ---------------------------------------------------------------------------
# UVM verification environment (05_Verification)
# ---------------------------------------------------------------------------
uvm_compile:
	./06_Tools_and_Scripts/compile/compile.sh

uvm_run:
	./06_Tools_and_Scripts/simulation/run_test.sh $(TEST) $(SEED)

regress:
	python3 06_Tools_and_Scripts/regression/regress.py --suite $(SUITE) --seeds $(SEEDS) --no-compile

cov:
	./06_Tools_and_Scripts/coverage/gen_coverage_report.sh
