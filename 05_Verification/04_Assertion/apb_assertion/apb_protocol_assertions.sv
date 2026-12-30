// ============================================================================
// APB protocol assertions (monitor-side, APB bridge PS2 -> timer)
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

  // PENABLE must only be asserted with PSEL
  a_penable_psel: assert property (penable |-> psel)
    else `uvm_error("APB_SVA", "PENABLE asserted without PSEL")

  // address / direction stable from SETUP to ACCESS
  a_addr_stable: assert property (psel && !penable |=> $stable(paddr) && $stable(pwrite))
    else `uvm_error("APB_SVA", "APB paddr/pwrite changed between SETUP and ACCESS")

  // write data stable from SETUP to ACCESS
  a_wdata_stable: assert property (psel && !penable && pwrite |=> $stable(pwdata))
    else `uvm_error("APB_SVA", "APB pwdata changed between SETUP and ACCESS")

  // control signals known when PSEL is active
  a_ctrl_known: assert property (psel |-> !$isunknown({penable, pwrite, paddr}))
    else `uvm_error("APB_SVA", "APB control signal is X/Z while PSEL=1")

  // read data known during ACCESS for reads
  a_rdata_known: assert property (psel && penable && !pwrite |-> !$isunknown(prdata))
    else `uvm_error("APB_SVA", "APB prdata is X/Z during read ACCESS")

endmodule
