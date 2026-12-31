// ============================================================================
// APB protocol assertions (monitor-side, APB bridge PS2 -> timer)
//   - PSEL2 is timer-slot local while PENABLE is shared by the bridge.
//     Therefore assertions are gated by PSEL=1; PENABLE=1 with PSEL=0
//     belongs to another slot and must not be reported as an error.
//   - Fixed two-cycle SETUP -> ACCESS interface, no PREADY/PSLVERR.
// ============================================================================
`timescale 1ns/100ps

module apb_protocol_assertions(
  input logic        clk,
  input logic        rst_n,
  input logic        psel,
  input logic        penable,
  input logic        pwrite,
  input logic [39:0] paddr,
  input logic [31:0] pwdata,
  input logic [31:0] prdata
);
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  default clocking cb @(posedge clk); endclocking
  default disable iff (!rst_n);

  // SETUP (psel=1, penable=0) must be followed by ACCESS (psel=1, penable=1)
  a_setup_to_access: assert property (psel && !penable |=> psel && penable)
    else `uvm_error("APB_SVA", "APB SETUP phase not followed by ACCESS phase")

  // ACCESS phase is exactly one cycle for this fixed two-cycle APB interface
  a_access_one_cycle: assert property (psel && penable |=> !(psel && penable))
    else `uvm_error("APB_SVA", "APB ACCESS phase held more than one cycle")

  // address / direction stable from SETUP to ACCESS (only when ACCESS occurs;
  // an aborted SETUP is reported by a_setup_to_access)
  a_addr_stable: assert property (
      psel && !penable |=> (!(psel && penable)) || ($stable(paddr) && $stable(pwrite)))
    else `uvm_error("APB_SVA", "APB paddr/pwrite changed between SETUP and ACCESS")

  // write data stable from SETUP to ACCESS (when ACCESS occurs)
  a_wdata_stable: assert property (
      psel && !penable && pwrite |=> (!(psel && penable)) || $stable(pwdata))
    else `uvm_error("APB_SVA", "APB pwdata changed between SETUP and ACCESS")

  // control signals known when timer PSEL is active
  a_ctrl_known: assert property (psel |-> !$isunknown({penable, pwrite, paddr}))
    else `uvm_error("APB_SVA", "APB control signal is X/Z while PSEL=1")

  a_wdata_known: assert property (psel && !penable && pwrite |-> !$isunknown(pwdata))
    else `uvm_error("APB_SVA", "APB pwdata is X/Z during write SETUP")

  // read data known during ACCESS for reads
  a_rdata_known: assert property (psel && penable && !pwrite |-> !$isunknown(prdata))
    else `uvm_error("APB_SVA", "APB prdata is X/Z during read ACCESS")

endmodule
