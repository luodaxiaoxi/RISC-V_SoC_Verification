# 03_Testcase

UVM 测试用例（每个目录一个测试类，全部注册到 `soc_uvm_pkg`）：

| 目录 | 测试类 | 状态 |
|---|---|---|
| `smoke_test/` | `soc_smoke_test` | PASS |
| `bus_test/` | `soc_bus_test` | PASS |
| `memory_test/` | `soc_memory_test` | PASS |
| `interrupt_test/` | `soc_interrupt_test`, `soc_plic_sources_test` | PASS |
| `bus_test/` | `soc_error_response_test` | PASS |
| `reset_test/` | `soc_reset_test` | PASS |
| `dma_test/` | `soc_dma_test` | 占位（无 DMA RTL） |
| `power_test/` | `soc_power_test` | 占位（无低功耗 RTL） |
| `stress_test/` | `soc_stress_test` | PASS（scenario 7 seeded random SRAM/Timer，nightly_random 3 seeds） |
| `env_selftest/` | `soc_env_selftest`, `soc_protocol_selftest`, `soc_completion_selftest`, `soc_memory_selftest`, `soc_timer_oracle_selftest`, `soc_bridge_selftest`, `soc_fw_fail_test` | PASS（环境/检查器自测 + FAIL 路径） |
| `ip_bench/` | `soc_timer_apb_bench_test`, `soc_sram_axi_bench_test`, `soc_rom_axi_bench_test`, `soc_bridge_bench_test` | PASS（独立 active IP/subsystem bench） |

基类在 `01_UVM_Environment/env/soc_base_test.svh`；用例通过 override
`configure_cfg()`（设置检查期望）和 `create_vseq()`（选择虚序列）来定制。
