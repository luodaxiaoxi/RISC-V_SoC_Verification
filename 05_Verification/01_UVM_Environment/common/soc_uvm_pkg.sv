// ============================================================================
// SoC UVM verification package
// ============================================================================
package soc_uvm_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // common
  `include "soc_defs.svh"
  `include "soc_shared_state.svh"
  `include "soc_agent_cfgs.svh"

  // transaction items
  `include "axi_item.svh"
  `include "apb_item.svh"
  `include "irq_item.svh"
  `include "reset_item.svh"

  // env config
  `include "soc_env_cfg.svh"

  // RAL
  `include "timer_reg_block.svh"
  `include "apb_reg_adapter.svh"

  // reference model (SV + DPI-C)
  `include "soc_ref_model.svh"
  `include "soc_memory_model.svh"
  `include "soc_timer_oracle.svh"

  // coverage
  `include "axi_cov.svh"
  `include "apb_cov.svh"
  `include "cross_cov.svh"
  `include "soc_func_cov.svh"
  `include "soc_coverage_collector.svh"

  // agents
  `include "axi_monitor.svh"
  `include "axi_driver.svh"
  `include "axi_agent.svh"
  `include "apb_monitor.svh"
  `include "apb_driver.svh"
  `include "apb_agent.svh"
  `include "irq_monitor.svh"
  `include "irq_agent.svh"
  `include "reset_driver.svh"
  `include "reset_monitor.svh"
  `include "reset_agent.svh"
  `include "soc_reset_seq.svh"

  // scoreboard / virtual sequencer / env
  `include "status_monitor.svh"
  `include "soc_scoreboard.svh"
  `include "soc_bridge_checker.svh"
  `include "soc_virtual_sequencer.svh"
  `include "soc_env.svh"

  // sequences
  `include "soc_base_vseq.svh"
  `include "soc_smoke_vseq.svh"
  `include "soc_reset_vseq.svh"
  `include "soc_interrupt_vseq.svh"
  `include "timer_irq_wait_seq.svh"
  `include "apb_timer_cfg_seq.svh"
  `include "sram_rw_seq.svh"
  `include "dma_transfer_seq.svh"

  // base test and concrete tests
  `include "soc_base_test.svh"
  `include "soc_smoke_test.svh"
  `include "soc_bus_test.svh"
  `include "soc_error_response_test.svh"
  `include "soc_memory_test.svh"
  `include "soc_dma_test.svh"
  `include "soc_interrupt_test.svh"
  `include "soc_plic_sources_test.svh"
  `include "soc_reset_test.svh"
  `include "soc_power_test.svh"
  `include "soc_stress_test.svh"
  `include "soc_env_selftest.svh"
  `include "soc_protocol_selftest.svh"
  `include "soc_completion_selftest.svh"
  `include "soc_memory_selftest.svh"
  `include "soc_timer_oracle_selftest.svh"
  `include "soc_bridge_selftest.svh"
  `include "soc_fw_fail_test.svh"
  `include "soc_timer_apb_bench_test.svh"
  `include "soc_sram_axi_bench_test.svh"
  `include "soc_rom_axi_bench_test.svh"
  `include "soc_bridge_bench_test.svh"
endpackage
