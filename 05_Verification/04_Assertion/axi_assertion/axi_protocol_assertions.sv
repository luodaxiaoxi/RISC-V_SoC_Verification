// ============================================================================
// AXI protocol assertions (monitor-side, bound on CPU BIU wires)
//   - VALID-qualified payload knownness (no X/Z)
//   - full payload stability while VALID && !READY (including ID/STRB/WID)
//   - no over-strong rules such as WLAST -> WVALID
// ============================================================================
`timescale 1ns/100ps

module axi_protocol_assertions(
  input logic        clk,
  input logic        rst_n,
  input logic        arvalid,
  input logic        arready,
  input logic [39:0] araddr,
  input logic [7:0]  arlen,
  input logic [2:0]  arsize,
  input logic [1:0]  arburst,
  input logic [7:0]  arid,
  input logic [2:0]  arprot,
  input logic [3:0]  arcache,
  input logic        arlock,
  input logic        awvalid,
  input logic        awready,
  input logic [39:0] awaddr,
  input logic [7:0]  awlen,
  input logic [2:0]  awsize,
  input logic [1:0]  awburst,
  input logic [7:0]  awid,
  input logic [2:0]  awprot,
  input logic [3:0]  awcache,
  input logic        awlock,
  input logic        wvalid,
  input logic        wready,
  input logic [127:0] wdata,
  input logic [15:0] wstrb,
  input logic        wlast,
  input logic [7:0]  wid,
  input logic        bvalid,
  input logic        bready,
  input logic [7:0]  bid,
  input logic [1:0]  bresp,
  input logic        rvalid,
  input logic        rready,
  input logic [127:0] rdata,
  input logic [7:0]  rid,
  input logic        rlast,
  input logic [1:0]  rresp
);
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  default clocking cb @(posedge clk); endclocking
  default disable iff (!rst_n);

  // --------------------------------------------------------------------------
  // VALID-qualified payload knownness (4-state check; invalid cycles ignored)
  // --------------------------------------------------------------------------
  a_ar_known: assert property (
      arvalid |-> !$isunknown({araddr, arlen, arsize, arburst,
                               arid, arprot, arcache, arlock}))
    else `uvm_error("AXI_SVA", "AR payload contains X/Z while ARVALID=1")

  a_aw_known: assert property (
      awvalid |-> !$isunknown({awaddr, awlen, awsize, awburst,
                               awid, awprot, awcache, awlock}))
    else `uvm_error("AXI_SVA", "AW payload contains X/Z while AWVALID=1")

  a_w_known: assert property (
      wvalid |-> !$isunknown({wdata, wstrb, wlast, wid}))
    else `uvm_error("AXI_SVA", "W payload contains X/Z while WVALID=1")

  a_b_known: assert property (
      bvalid |-> !$isunknown({bid, bresp}))
    else `uvm_error("AXI_SVA", "B payload contains X/Z while BVALID=1")

  a_r_known: assert property (
      rvalid |-> !$isunknown({rid, rdata, rresp, rlast}))
    else `uvm_error("AXI_SVA", "R payload contains X/Z while RVALID=1")

  // --------------------------------------------------------------------------
  // Full payload stability while VALID && !READY
  // --------------------------------------------------------------------------
  property p_ar_stable;
    arvalid && !arready |=> arvalid &&
      $stable(araddr) && $stable(arlen) && $stable(arsize) &&
      $stable(arburst) && $stable(arid) && $stable(arprot) &&
      $stable(arcache) && $stable(arlock);
  endproperty
  a_ar_stable: assert property (p_ar_stable)
    else `uvm_error("AXI_SVA", "AR payload changed while waiting for arready")

  property p_aw_stable;
    awvalid && !awready |=> awvalid &&
      $stable(awaddr) && $stable(awlen) && $stable(awsize) &&
      $stable(awburst) && $stable(awid) && $stable(awprot) &&
      $stable(awcache) && $stable(awlock);
  endproperty
  a_aw_stable: assert property (p_aw_stable)
    else `uvm_error("AXI_SVA", "AW payload changed while waiting for awready")

  property p_w_stable;
    wvalid && !wready |=> wvalid &&
      $stable(wdata) && $stable(wstrb) && $stable(wlast) && $stable(wid);
  endproperty
  a_w_stable: assert property (p_w_stable)
    else `uvm_error("AXI_SVA", "W payload changed while waiting for wready")

  property p_b_stable;
    bvalid && !bready |=> bvalid && $stable(bid) && $stable(bresp);
  endproperty
  a_b_stable: assert property (p_b_stable)
    else `uvm_error("AXI_SVA", "B payload changed while waiting for bready")

  property p_r_stable;
    rvalid && !rready |=> rvalid &&
      $stable(rid) && $stable(rdata) && $stable(rlast) && $stable(rresp);
  endproperty
  a_r_stable: assert property (p_r_stable)
    else `uvm_error("AXI_SVA", "R payload changed while waiting for rready")

  // Control valid signals must not be X after reset
  a_ctrl_known: assert property (!$isunknown({arvalid, awvalid, wvalid, bvalid, rvalid}))
    else `uvm_error("AXI_SVA", "AXI VALID signal is X/Z")

endmodule
