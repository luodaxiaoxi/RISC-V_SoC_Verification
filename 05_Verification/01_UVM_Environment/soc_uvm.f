// ============================================================================
// SoC UVM environment filelist
// Requires PROJECT_ROOT env var
// ============================================================================
+incdir+${PROJECT_ROOT}/05_Verification/01_UVM_Environment/common
+incdir+${PROJECT_ROOT}/05_Verification/01_UVM_Environment/agent/axi_agent
+incdir+${PROJECT_ROOT}/05_Verification/01_UVM_Environment/agent/apb_agent
+incdir+${PROJECT_ROOT}/05_Verification/01_UVM_Environment/agent/irq_agent
+incdir+${PROJECT_ROOT}/05_Verification/01_UVM_Environment/agent/reset_agent
+incdir+${PROJECT_ROOT}/05_Verification/01_UVM_Environment/agent/status_agent
+incdir+${PROJECT_ROOT}/05_Verification/01_UVM_Environment/env
+incdir+${PROJECT_ROOT}/05_Verification/01_UVM_Environment/env/ral
+incdir+${PROJECT_ROOT}/05_Verification/01_UVM_Environment/scoreboard
+incdir+${PROJECT_ROOT}/05_Verification/01_UVM_Environment/reference_model
+incdir+${PROJECT_ROOT}/05_Verification/01_UVM_Environment/virtual_sequencer
+incdir+${PROJECT_ROOT}/05_Verification/02_Sequence/bus_sequence
+incdir+${PROJECT_ROOT}/05_Verification/02_Sequence/memory_sequence
+incdir+${PROJECT_ROOT}/05_Verification/02_Sequence/dma_sequence
+incdir+${PROJECT_ROOT}/05_Verification/02_Sequence/interrupt_sequence
+incdir+${PROJECT_ROOT}/05_Verification/02_Sequence/soc_virtual_sequence
+incdir+${PROJECT_ROOT}/05_Verification/03_Testcase/smoke_test
+incdir+${PROJECT_ROOT}/05_Verification/03_Testcase/bus_test
+incdir+${PROJECT_ROOT}/05_Verification/03_Testcase/memory_test
+incdir+${PROJECT_ROOT}/05_Verification/03_Testcase/dma_test
+incdir+${PROJECT_ROOT}/05_Verification/03_Testcase/interrupt_test
+incdir+${PROJECT_ROOT}/05_Verification/03_Testcase/reset_test
+incdir+${PROJECT_ROOT}/05_Verification/03_Testcase/power_test
+incdir+${PROJECT_ROOT}/05_Verification/03_Testcase/stress_test
+incdir+${PROJECT_ROOT}/05_Verification/03_Testcase/env_selftest
+incdir+${PROJECT_ROOT}/05_Verification/03_Testcase/ip_bench
+incdir+${PROJECT_ROOT}/05_Verification/05_Coverage/functional_coverage
+incdir+${PROJECT_ROOT}/05_Verification/05_Coverage/protocol_coverage
+incdir+${PROJECT_ROOT}/05_Verification/05_Coverage/cross_coverage

// ---------------- RTL (minimal SoC, reuses 04_RTL filelist) ----------------
-f ${PROJECT_ROOT}/04_RTL/soc_top/soc_min.fl

// ---------------- Verification interfaces / assertions ----------------
${PROJECT_ROOT}/05_Verification/01_UVM_Environment/common/soc_if.sv
${PROJECT_ROOT}/05_Verification/04_Assertion/axi_assertion/axi_protocol_assertions.sv
${PROJECT_ROOT}/05_Verification/04_Assertion/apb_assertion/apb_protocol_assertions.sv
${PROJECT_ROOT}/05_Verification/04_Assertion/reset_assertion/reset_assertions.sv
${PROJECT_ROOT}/05_Verification/04_Assertion/soc_assertion/soc_assertions.sv

// ---------------- UVM package & testbench top ----------------
${PROJECT_ROOT}/05_Verification/01_UVM_Environment/common/soc_uvm_pkg.sv
${PROJECT_ROOT}/05_Verification/01_UVM_Environment/tb/bridge_bench_harness.sv
${PROJECT_ROOT}/05_Verification/01_UVM_Environment/tb/tb_top.sv
