# CDC Scripts

The minimal SoC is single-clock (`per_clk == pll_cpu_clk == i_pad_clk`) and
has no asynchronous clock domains, so CDC analysis is currently trivial.

When additional clock domains are integrated (e.g., low-power/PMU with a slow
clock, JTAG jtag_tclk), use SpyGlass CDC (`cdc/cdc_verify_struct`) on the
full RTL filelist:

- Identify clock domains and resets in an SGDC file (constraints)
- Run SpyGlass CDC goal `cdc/cdc_verify_struct`
- Review crossing synchronizers (2-flop sync / handshake)
- Store reports under `08_Analysis_and_Signoff/03_CDC_Report/`
