// ============================================================================
// Standalone bridge / subsystem bench harness (EV-10)
//   AXI master (active IP bench) -> axi2ahb -> ahb -> ahb2apb -> apb_bridge
//     -> timer IP
//   No C910 CPU or SoC interconnect is needed. AHB s1/s3 are tied OKAY;
//   only the timer APB slot (PS2) is active and observed.
// ============================================================================
`timescale 1ns/100ps

module bridge_bench_harness(
  axi_if bus_axi,
  apb_if bus_apb,
  input  logic clk,
  input  logic rst_n
);

  // AXI2AHB output wires
  wire         arready_s2, awready_s2, wready_s2;
  wire         bvalid_s2, rvalid_s2, rlast_s2;
  wire [7:0]   bid_s2, rid_s2;
  wire [1:0]   bresp_s2, rresp_s2;
  wire [127:0] rdata_s2;

  assign bus_axi.arready = arready_s2;
  assign bus_axi.awready = awready_s2;
  assign bus_axi.wready  = wready_s2;
  assign bus_axi.bid     = bid_s2;
  assign bus_axi.bresp   = bresp_s2;
  assign bus_axi.bvalid  = bvalid_s2;
  assign bus_axi.rid     = rid_s2;
  assign bus_axi.rdata   = rdata_s2;
  assign bus_axi.rlast   = rlast_s2;
  assign bus_axi.rresp   = rresp_s2;
  assign bus_axi.rvalid  = rvalid_s2;

  // AXI2AHB output AHB master signals
  wire [39:0]  biu_pad_haddr;
  wire [2:0]   biu_pad_hburst;
  wire         biu_pad_hbusreq;
  wire         biu_pad_hlock;
  wire [3:0]   biu_pad_hprot;
  wire [2:0]   biu_pad_hsize;
  wire [1:0]   biu_pad_htrans;
  wire [127:0] biu_pad_hwdata;
  wire         biu_pad_hwrite;
  wire         pad_biu_hgrant;
  wire [127:0] pad_biu_hrdata;
  wire         pad_biu_hready;
  wire [1:0]   pad_biu_hresp;

  wire [39:0]  haddr_dly;
  wire [1:0]   biu_pad_htrans_dly;
  wire         biu_pad_hwrite_dly;

  axi2ahb x_axi2ahb (
    .biu_pad_araddr   (bus_axi.araddr),
    .biu_pad_arburst  (bus_axi.arburst),
    .biu_pad_arcache  (bus_axi.arcache),
    .biu_pad_arid     (bus_axi.arid),
    .biu_pad_arlen    (bus_axi.arlen),
    .biu_pad_arlock   (bus_axi.arlock),
    .biu_pad_arprot   (bus_axi.arprot),
    .biu_pad_arsize   (bus_axi.arsize),
    .biu_pad_artrust  (1'b0),
    .biu_pad_arvalid  (bus_axi.arvalid),
    .biu_pad_awaddr   (bus_axi.awaddr),
    .biu_pad_awburst  (bus_axi.awburst),
    .biu_pad_awcache  (bus_axi.awcache),
    .biu_pad_awid     (bus_axi.awid),
    .biu_pad_awlen    (bus_axi.awlen),
    .biu_pad_awlock   (bus_axi.awlock),
    .biu_pad_awprot   (bus_axi.awprot),
    .biu_pad_awsize   (bus_axi.awsize),
    .biu_pad_awvalid  (bus_axi.awvalid),
    .biu_pad_bready   (bus_axi.bready),
    .biu_pad_haddr    (biu_pad_haddr),
    .biu_pad_hburst   (biu_pad_hburst),
    .biu_pad_hbusreq  (biu_pad_hbusreq),
    .biu_pad_hlock    (biu_pad_hlock),
    .biu_pad_hprot    (biu_pad_hprot),
    .biu_pad_hsize    (biu_pad_hsize),
    .biu_pad_htrans   (biu_pad_htrans),
    .biu_pad_hwdata   (biu_pad_hwdata),
    .biu_pad_hwrite   (biu_pad_hwrite),
    .biu_pad_rready   (bus_axi.rready),
    .biu_pad_wdata    (bus_axi.wdata),
    .biu_pad_wid      (bus_axi.wid),
    .biu_pad_wlast    (bus_axi.wlast),
    .biu_pad_wstrb    (bus_axi.wstrb),
    .biu_pad_wvalid   (bus_axi.wvalid),
    .pad_biu_arready  (arready_s2),
    .pad_biu_awready  (awready_s2),
    .pad_biu_bid      (bid_s2),
    .pad_biu_bresp    (bresp_s2),
    .pad_biu_bvalid   (bvalid_s2),
    .pad_biu_hgrant   (pad_biu_hgrant),
    .pad_biu_hrdata   (pad_biu_hrdata),
    .pad_biu_hready   (pad_biu_hready),
    .pad_biu_hresp    (pad_biu_hresp),
    .pad_biu_rdata    (rdata_s2),
    .pad_biu_rid      (rid_s2),
    .pad_biu_rlast    (rlast_s2),
    .pad_biu_rresp    (rresp_s2),
    .pad_biu_rvalid   (rvalid_s2),
    .pad_biu_wready   (wready_s2),
    .pad_cpu_rst_b    (rst_n),
    .pll_core_cpuclk  (clk)
  );

  assign #1 biu_pad_htrans_dly[1:0] = biu_pad_htrans[1:0];
  assign #1 haddr_dly[39:0]         = biu_pad_haddr[39:0];
  assign #1 biu_pad_hwrite_dly      = biu_pad_hwrite;

  // AHB interconnect s1/s2/s3
  wire [39:0]  haddr_s1, haddr_s2, haddr_s3;
  wire [2:0]   hburst_s1, hburst_s2, hburst_s3;
  wire         hmastlock;
  wire [3:0]   hprot_s1, hprot_s2, hprot_s3;
  wire [2:0]   hsize_s1, hsize_s2, hsize_s3;
  wire [1:0]   htrans_s1, htrans_s2, htrans_s3;
  wire [127:0] hwdata_s1, hwdata_s2, hwdata_s3;
  wire         hwrite_s1, hwrite_s2, hwrite_s3;
  wire [127:0] hrdata_s1, hrdata_s2, hrdata_s3;
  wire         hready_s1, hready_s2, hready_s3;
  wire [1:0]   hresp_s1, hresp_s2, hresp_s3;
  wire         hsel_s1, hsel_s2, hsel_s3;

  ahb x_ahb (
    .biu_pad_haddr      (haddr_dly),
    .biu_pad_hburst     (biu_pad_hburst),
    .biu_pad_hbusreq    (biu_pad_hbusreq),
    .biu_pad_hlock      (biu_pad_hlock),
    .biu_pad_hprot      (biu_pad_hprot),
    .biu_pad_hsize      (biu_pad_hsize),
    .biu_pad_htrans     (biu_pad_htrans_dly),
    .biu_pad_hwdata     (biu_pad_hwdata),
    .biu_pad_hwrite     (biu_pad_hwrite_dly),
    .haddr_s1           (haddr_s1),
    .haddr_s2           (haddr_s2),
    .haddr_s3           (haddr_s3),
    .hburst_s1          (hburst_s1),
    .hburst_s2          (hburst_s2),
    .hburst_s3          (hburst_s3),
    .hmastlock          (hmastlock),
    .hprot_s1           (hprot_s1),
    .hprot_s2           (hprot_s2),
    .hprot_s3           (hprot_s3),
    .hrdata_s1          (hrdata_s1),
    .hrdata_s2          (hrdata_s2),
    .hrdata_s3          (hrdata_s3),
    .hready_s1          (hready_s1),
    .hready_s2          (hready_s2),
    .hready_s3          (hready_s3),
    .hresp_s1           (hresp_s1),
    .hresp_s2           (hresp_s2),
    .hresp_s3           (hresp_s3),
    .hsel_s1            (hsel_s1),
    .hsel_s2            (hsel_s2),
    .hsel_s3            (hsel_s3),
    .hsize_s1           (hsize_s1),
    .hsize_s2           (hsize_s2),
    .hsize_s3           (hsize_s3),
    .htrans_s1          (htrans_s1),
    .htrans_s2          (htrans_s2),
    .htrans_s3          (htrans_s3),
    .hwdata_s1          (hwdata_s1),
    .hwdata_s2          (hwdata_s2),
    .hwdata_s3          (hwdata_s3),
    .hwrite_s1          (hwrite_s1),
    .hwrite_s2          (hwrite_s2),
    .hwrite_s3          (hwrite_s3),
    .pad_biu_hgrant     (pad_biu_hgrant),
    .pad_biu_hrdata     (pad_biu_hrdata),
    .pad_biu_hready     (pad_biu_hready),
    .pad_biu_hresp      (pad_biu_hresp),
    .pad_cpu_rst_b      (rst_n),
    .pll_core_cpuclk    (clk)
  );

  assign hrdata_s1 = 128'b0;
  assign hready_s1 = 1'b1;
  assign hresp_s1  = 2'b00;
  assign hrdata_s3 = 128'b0;
  assign hready_s3 = 1'b1;
  assign hresp_s3  = 2'b00;

  // AHB -> APB bridge chain
  wire [39:0]  apb_haddr;
  wire [2:0]   apb_hburst;
  wire         apb_hsel;
  wire [2:0]   apb_hsize;
  wire [1:0]   apb_htrans;
  wire [31:0]  apb_hwdata;
  wire         apb_hwrite;
  wire [31:0]  apb_hrdata;
  wire         apb_hready;
  wire [1:0]   apb_hresp;

  wire [39:0]  apb_xx_paddr;
  wire         apb_xx_penable;
  wire [31:0]  apb_xx_pwdata;
  wire         apb_xx_pwrite;
  wire         psel_s1, psel_s2, psel_s3, psel_s4, psel_s5, psel_s6, psel_s7;
  wire [31:0]  prdata_s1, prdata_s2, prdata_s3, prdata_s4;
  wire [31:0]  prdata_s5, prdata_s6, prdata_s7;
  wire [31:0]  tim_apb_prdata;
  wire [3:0]   tim_irq;

  ahb2apb x_ahb2apb (
    .apb_haddr       (apb_haddr),
    .apb_hburst      (apb_hburst),
    .apb_hrdata      (apb_hrdata),
    .apb_hready      (apb_hready),
    .apb_hresp       (apb_hresp),
    .apb_hsel        (apb_hsel),
    .apb_hsize       (apb_hsize),
    .apb_htrans      (apb_htrans),
    .apb_hwdata      (apb_hwdata),
    .apb_hwrite      (apb_hwrite),
    .haddr_s2        (haddr_s2),
    .hburst_s2       (hburst_s2),
    .hmastlock       (hmastlock),
    .hprot_s2        (hprot_s2),
    .hrdata_s2       (hrdata_s2),
    .hready_s2       (hready_s2),
    .hresp_s2        (hresp_s2),
    .hsel_s2         (hsel_s2),
    .hsize_s2        (hsize_s2),
    .htrans_s2       (htrans_s2),
    .hwdata_s2       (hwdata_s2),
    .hwrite_s2       (hwrite_s2),
    .pad_cpu_rst_b   (rst_n),
    .pll_core_cpuclk (clk)
  );

  apb_bridge x_apb_bridge (
    .apb_harb_hrdata   (apb_hrdata),
    .apb_harb_hready   (apb_hready),
    .apb_harb_hresp    (apb_hresp),
    .apb_xx_paddr      (apb_xx_paddr),
    .apb_xx_penable    (apb_xx_penable),
    .apb_xx_pwdata     (apb_xx_pwdata),
    .apb_xx_pwrite     (apb_xx_pwrite),
    .harb_apb_hsel     (apb_hsel),
    .harb_xx_haddr     (apb_haddr),
    .harb_xx_hwdata    (apb_hwdata),
    .harb_xx_hwrite    (apb_hwrite),
    .hclk              (clk),
    .hrst_b            (rst_n),
    .prdata_s1         (prdata_s1),
    .prdata_s2         (tim_apb_prdata),
    .prdata_s3         (prdata_s3),
    .prdata_s4         (prdata_s4),
    .prdata_s5         (prdata_s5),
    .prdata_s6         (prdata_s6),
    .prdata_s7         (prdata_s7),
    .psel_s1           (psel_s1),
    .psel_s2           (psel_s2),
    .psel_s3           (psel_s3),
    .psel_s4           (psel_s4),
    .psel_s5           (psel_s5),
    .psel_s6           (psel_s6),
    .psel_s7           (psel_s7)
  );

  assign prdata_s1 = 32'h0;
  assign prdata_s3 = 32'h0;
  assign prdata_s4 = 32'h0;
  assign prdata_s5 = 32'h0;
  assign prdata_s6 = 32'h0;
  assign prdata_s7 = 32'h0;

  timer x_bridge_timer (
    .paddr     (apb_xx_paddr[15:0]),
    .pclk      (clk),
    .penable   (apb_xx_penable),
    .prdata    (tim_apb_prdata),
    .presetn   (rst_n),
    .psel      (psel_s2),
    .pwdata    (apb_xx_pwdata),
    .pwrite    (apb_xx_pwrite),
    .timer_int (tim_irq)
  );

  // APB observation interface (PS2 timer slot)
  assign bus_apb.psel    = psel_s2;
  assign bus_apb.penable = apb_xx_penable;
  assign bus_apb.pwrite  = apb_xx_pwrite;
  assign bus_apb.paddr   = apb_xx_paddr;
  assign bus_apb.pwdata  = apb_xx_pwdata;
  assign bus_apb.prdata  = tim_apb_prdata;

endmodule
