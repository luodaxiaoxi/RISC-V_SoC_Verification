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

  // Drive reset on the non-sampling (negedge) edge to avoid posedge races
  // with monitor clocking blocks and DUT reset synchronizers.
  clocking drv_cb @(negedge clk);
    default output #0;
    output rst_n;
  endclocking

  clocking mon_cb @(posedge clk);
    default input #1step;
    input rst_n;
  endclocking
endinterface

// ----------------------------------------------------------------------------
// AXI4 128-bit master interface monitor (CPU BIU)
//   - 40-bit address, 128-bit data, 8-bit ARID/AWID/RID/BID, 16-bit WSTRB
//   - WID is synthetic: wid_for_axi4 assigns AWID in AW acceptance order
//     (transaction-ordered W bursts, no AXI3 W interleaving).
//   - Protocol contract: see 00_Verification_Plan/Verification_Requirements.md
// ----------------------------------------------------------------------------
interface axi_if(input logic clk, input logic rst_n);
  int unsigned  if_id = 0;  // TB instance identity for VIF isolation checks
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

  // PLIC observable context for timer sources 18..21 (EV-09)
  logic [3:0]   plic_src_pending;
  logic [3:0]   plic_src_enable;
  logic [3:0]   plic_src_active;
  logic [19:0]  plic_src_prio;       // 4 x 5-bit priority
  logic [4:0]   plic_threshold_m;
  logic [3:0]   plic_claim_vld;
  logic [3:0]   plic_cmplt_vld;
  logic [9:0]   plic_mclaim_id;

  clocking mon_cb @(posedge clk);
    default input #1step;
    input timer_irq, xx_intc_vld, plic_core0_me_int;
    input plic_src_pending, plic_src_enable, plic_src_active,
          plic_src_prio, plic_threshold_m, plic_claim_vld,
          plic_cmplt_vld, plic_mclaim_id;
  endclocking
endinterface

// ----------------------------------------------------------------------------
// IP bench control interface (independent from SoC/DUT reset)
// ----------------------------------------------------------------------------
interface ip_ctrl_if(input logic clk);
  logic rst_n = 1'b0;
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
