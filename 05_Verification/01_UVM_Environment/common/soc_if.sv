// ============================================================================
// Verification interfaces for the minimal C910 SoC
// ============================================================================
`timescale 1ns/100ps

// ----------------------------------------------------------------------------
// Clock / reset interface
// ----------------------------------------------------------------------------
interface clk_rst_if;
  logic clk = 1'b0;
  logic rst_n = 1'b0;
endinterface

// ----------------------------------------------------------------------------
// AXI4-Lite/128-bit master interface monitor (CPU BIU)
// ----------------------------------------------------------------------------
interface axi_if(input logic clk, input logic rst_n);
  logic [39:0]  araddr;
  logic [1:0]   arburst;
  logic [3:0]   arcache;
  logic [7:0]   arid;
  logic [7:0]   arlen;
  logic         arlock;
  logic [2:0]   arprot;
  logic [2:0]   arsize;
  logic         arvalid;
  logic         arready;

  logic [39:0]  awaddr;
  logic [1:0]   awburst;
  logic [3:0]   awcache;
  logic [7:0]   awid;
  logic [7:0]   awlen;
  logic         awlock;
  logic [2:0]   awprot;
  logic [2:0]   awsize;
  logic         awvalid;
  logic         awready;

  logic [127:0] wdata;
  logic [7:0]   wid;
  logic         wlast;
  logic [15:0]  wstrb;
  logic         wvalid;
  logic         wready;

  logic [7:0]   bid;
  logic [1:0]   bresp;
  logic         bvalid;
  logic         bready;

  logic [127:0] rdata;
  logic [7:0]   rid;
  logic         rlast;
  logic [1:0]   rresp;
  logic         rvalid;
  logic         rready;

  clocking mon_cb @(posedge clk);
    default input #1step;
    input araddr, arburst, arcache, arid, arlen, arlock, arprot, arsize, arvalid, arready;
    input awaddr, awburst, awcache, awid, awlen, awlock, awprot, awsize, awvalid, awready;
    input wdata, wid, wlast, wstrb, wvalid, wready;
    input bid, bresp, bvalid, bready;
    input rdata, rid, rlast, rresp, rvalid, rready;
  endclocking
endinterface

// ----------------------------------------------------------------------------
// APB interface monitor (APB bridge master side -> timer slave PS2)
// ----------------------------------------------------------------------------
interface apb_if(input logic clk, input logic rst_n);
  logic         psel;
  logic         penable;
  logic         pwrite;
  logic [39:0]  paddr;
  logic [31:0]  pwdata;
  logic [31:0]  prdata;

  clocking mon_cb @(posedge clk);
    default input #1step;
    input psel, penable, pwrite, paddr, pwdata, prdata;
  endclocking
endinterface

// ----------------------------------------------------------------------------
// Interrupt monitor interface
// ----------------------------------------------------------------------------
interface irq_if(input logic clk, input logic rst_n);
  logic [3:0]   timer_irq;
  logic [39:0]  xx_intc_vld;
  logic         plic_core0_me_int;

  clocking mon_cb @(posedge clk);
    default input #1step;
    input timer_irq, xx_intc_vld, plic_core0_me_int;
  endclocking
endinterface

// ----------------------------------------------------------------------------
// SoC status / firmware completion monitor interface
// ----------------------------------------------------------------------------
interface status_if(input logic clk, input logic rst_n);
  logic [63:0]  wb0;
  logic [63:0]  wb1;
  logic [63:0]  wb2;
  logic         pass_detect;
  logic         fail_detect;
  logic [31:0]  cycle_count;

  clocking mon_cb @(posedge clk);
    default input #1step;
    input wb0, wb1, wb2, pass_detect, fail_detect, cycle_count;
  endclocking
endinterface
