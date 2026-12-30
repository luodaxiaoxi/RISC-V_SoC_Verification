# Formal Verification Scripts

No formal tool is installed/configured in this environment yet (JasperGold / VC Formal).
Suggested setup once available:

1. Extract RTL properties already written in `05_Verification/04_Assertion/`:
   - AXI handshake stability (ar/aw/w/b/r valid-ready payload stability)
   - APB setup→access protocol
   - SoC assertion: `xx_intc_vld[5:2] == timer_irq[3:0]`
2. Add formal top `04_RTL/soc_top/soc_top.v` with assumptions on AXI slave responses
   (`axi_slave128`, `axi_rom128`, `axi_err128`) and timer input assumptions.
3. Key proofs to attempt on the minimal SoC:
   - irq_concentrator mapping (pure combinational, trivial)
   - APB protocol conversion (ahb2apb + apb_bridge)
   - timer counter/raw interrupt behavior
   - AXI interconnect address decode exclusivity (each address hits at most one slave)
4. Store reports under `08_Analysis_and_Signoff/02_Formal_Report/`.
