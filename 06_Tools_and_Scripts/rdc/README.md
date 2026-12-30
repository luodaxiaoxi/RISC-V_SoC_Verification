# RDC (Reset Domain Crossing) Scripts

The minimal SoC has a single reset (`i_pad_rst_b` -> clk_rst_gen synchronizer
-> `pad_cpu_rst_b`), so RDC analysis is trivial today.

When multiple resets are added (per-core reset, debug reset, power-on reset),
use SpyGlass RDC / VC SpyGlass RDC to check crossings between asynchronous
reset domains. Store reports under `08_Analysis_and_Signoff/04_RDC_Report/`.
