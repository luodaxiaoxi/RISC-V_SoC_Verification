#!/bin/bash
# Example site environment configuration for RISC-V_SoC_Verification.
# Copy to 06_Tools_and_Scripts/config/env.sh (local, do not commit site
# credentials or license files) and source it before running tools:
#   source 06_Tools_and_Scripts/config/env.sh

# Synopsys VCS-MX (supported: O-2018.09-1, UVM 1.2 via -ntb_opts uvm-1.2)
export VCS_HOME=${VCS_HOME:-/home/synopsys/vcs-mx/O-2018.09-1}
export VCS_ARCH_OVERRIDE=${VCS_ARCH_OVERRIDE:-linux}

# License server setting: use your site's licensed server; never store license
# files, tokens or credentials in the repository.
export SNPSLMD_LICENSE_FILE=${SNPSLMD_LICENSE_FILE:-27000@localhost}

# Nuclei RISC-V GCC toolchain wrapper directory
export TOOL_EXTENSION=${TOOL_EXTENSION:-/home/ICer/c910_toolchain/bin}

# Optional tools
export VERDI_HOME=${VERDI_HOME:-/home/synopsys/verdi/Verdi_O-2018.09-SP2}
export SPYGLASS_HOME=${SPYGLASS_HOME:-/home/synopsys/spyglass/SPYGLASS2018.09-1}
