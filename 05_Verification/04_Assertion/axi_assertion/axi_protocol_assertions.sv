// ============================================================================
// AXI protocol assertions (monitor-side, bound on CPU BIU wires)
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
  input logic        awvalid,
  input logic        awready,
  input logic [39:0] awaddr,
  input logic [7:0]  awlen,
  input logic [2:0]  awsize,
  input logic [1:0]  awburst,
  input logic        wvalid,
  input logic        wready,
  input logic        wlast,
  input logic [15:0] wstrb,
  input logic        bvalid,
  input logic        bready,
  input logic [1:0]  bresp,
  input logic        rvalid,
  input logic        rready,
  input logic        rlast,
  input logic [1:0]  rresp
);
  import uvm_pkg::*;
  `include "uvm_macros.svh"

  default clocking cb @(posedge clk); endclocking
  default disable iff (!rst_n);

  // Address/control payload must remain stable while valid && !ready
  property p_ar_stable;
    arvalid && !arready |=> arvalid && $stable(araddr) && $stable(arlen) &&
                            $stable(arsize) && $stable(arburst);
  endproperty
  a_ar_stable: assert property (p_ar_stable)
    else `uvm_error("AXI_SVA", "AR payload changed while waiting for arready")

  property p_aw_stable;
    awvalid && !awready |=> awvalid && $stable(awaddr) && $stable(awlen) &&
                            $stable(awsize) && $stable(awburst);
  endproperty
  a_aw_stable: assert property (p_aw_stable)
    else `uvm_error("AXI_SVA", "AW payload changed while waiting for awready")

  property p_w_stable;
    wvalid && !wready |=> wvalid && $stable(wlast) && $stable(wstrb);
  endproperty
  a_w_stable: assert property (p_w_stable)
    else `uvm_error("AXI_SVA", "W payload changed while waiting for wready")

  property p_b_stable;
    bvalid && !bready |=> bvalid && $stable(bresp);
  endproperty
  a_b_stable: assert property (p_b_stable)
    else `uvm_error("AXI_SVA", "B response changed while waiting for bready")

  property p_r_stable;
    rvalid && !rready |=> rvalid && $stable(rlast) && $stable(rresp);
  endproperty
  a_r_stable: assert property (p_r_stable)
    else `uvm_error("AXI_SVA", "R response changed while waiting for rready")

  // Valid signals must not be X after reset
  a_ctrl_known: assert property (!$isunknown({arvalid, awvalid, wvalid, bvalid, rvalid}))
    else `uvm_error("AXI_SVA", "AXI VALID signal is X/Z")

endmodule
