# UPF / Low-Power Simulation Scripts

The minimal SoC (`04_RTL/low_power/` is a placeholder) has no power domains
or UPF file yet.

Local tool note:
- Installed VCS-MX O-2018.09-1 does NOT support UPF power-aware simulation
  (upstream openc910 docs require VCS 2020.12+; a UPF=on trial failed with
  missing MVDBGEN license). Incisive 15.2 is also too old.
- Reference UPF example lives in the openc910 smart_run repo:
  `/home/ICer/ic_prjs/openc910/smart_run/impl/upf/example_cpu_power_spec.upf`

When low-power logic (PMU, isolation/retention) is integrated:
1. Write `04_RTL/low_power/` RTL and top-level power switch connections
2. Add `soc_top.upf` under this directory
3. Simulate with VCS 2020.12+ using `-upf <file> +define+UPF_INCLUDED`
4. Store reports under `08_Analysis_and_Signoff/06_UPF_Report/`
