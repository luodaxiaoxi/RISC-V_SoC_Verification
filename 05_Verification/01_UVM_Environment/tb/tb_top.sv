// ============================================================================
// UVM testbench top for the minimal C910 SoC
//   - drives clock, connects DUT (soc_top)
//   - probes internal AXI / APB / IRQ / status signals into interfaces
//   - loads firmware .pat images into ROM / SRAM models (backdoor)
//   - instantiates SVA assertion modules
//   - registers interfaces into uvm_config_db and starts run_test()
// ============================================================================
`timescale 1ns/100ps

module tb_top;
  import uvm_pkg::*;
  import soc_uvm_pkg::*;
  `include "uvm_macros.svh"

  // --------------------------------------------------------------------------
  // Interfaces
  // --------------------------------------------------------------------------
  clk_rst_if crg_if();
  axi_if     axi_vif(.clk(crg_if.clk), .rst_n(crg_if.rst_n));
  axi_if     axi_alt_vif(.clk(crg_if.clk), .rst_n(1'b1)); // idle VIF for env/protocol selftest
  apb_if     apb_vif(.clk(crg_if.clk), .rst_n(crg_if.rst_n));
  apb_if     apb_alt_vif(.clk(crg_if.clk), .rst_n(1'b1)); // idle VIF for protocol selftest
  irq_if     irq_vif(.clk(crg_if.clk), .rst_n(crg_if.rst_n));

  // Independent IP bench interfaces/DUT (active drivers only used by IP tests)
  ip_ctrl_if ip_ctrl(.clk(crg_if.clk));
  apb_if     ip_apb_vif(.clk(crg_if.clk), .rst_n(ip_ctrl.rst_n));
  axi_if     ip_axi_vif(.clk(crg_if.clk), .rst_n(ip_ctrl.rst_n));
  axi_if     ip_axi_rom_vif(.clk(crg_if.clk), .rst_n(ip_ctrl.rst_n));
  axi_if     ip_bridge_axi_vif(.clk(crg_if.clk), .rst_n(ip_ctrl.rst_n));
  apb_if     ip_bridge_apb_vif(.clk(crg_if.clk), .rst_n(ip_ctrl.rst_n));

  // --------------------------------------------------------------------------
  // DUT
  // --------------------------------------------------------------------------
  soc_top dut (
    .i_pad_clk   (crg_if.clk),
    .i_pad_rst_b (crg_if.rst_n)
  );

  // --------------------------------------------------------------------------
  // Completion mailbox configuration (EV-06): test_id/scenario/seed come from
  // plusargs; epoch tracks TB reset assertions (initial reset = epoch 1).
  // The mailbox config registers are read by firmware over APB PS3.
  // --------------------------------------------------------------------------
  integer sw_test_id;
  integer sw_scenario;
  integer sw_seed;
  integer tb_epoch;
  initial begin
    if (!$value$plusargs("SW_TEST_ID=%d", sw_test_id)) sw_test_id = 1;
    if (!$value$plusargs("SW_SCENARIO=%d", sw_scenario)) sw_scenario = 0;
    if (!$value$plusargs("SW_SEED=%d", sw_seed)) sw_seed = 0;
    tb_epoch = 1;
    dut.x_mailbox.cfg_word = {sw_test_id[7:0], tb_epoch[7:0],
                              sw_scenario[7:0], 8'hA5};
    dut.x_mailbox.cfg_seed = sw_seed;
  end
  always @(negedge crg_if.rst_n) begin
    if ($time > 0) begin
      tb_epoch = tb_epoch + 1;
      dut.x_mailbox.cfg_word = {sw_test_id[7:0], tb_epoch[7:0],
                                sw_scenario[7:0], 8'hA5};
    end
  end

  // --------------------------------------------------------------------------
  // Clock generation (100 MHz)
  // --------------------------------------------------------------------------
  initial begin
    crg_if.clk = 1'b0;
    forever #5 crg_if.clk = ~crg_if.clk;
  end

  // --------------------------------------------------------------------------
  // Idle alternate AXI interface for VIF isolation selftest + instance IDs
  // --------------------------------------------------------------------------
  initial begin
    axi_vif.if_id = 1;
    axi_alt_vif.if_id = 2;
    axi_alt_vif.araddr = '0;  axi_alt_vif.arburst = '0; axi_alt_vif.arcache = '0;
    axi_alt_vif.arid = '0;    axi_alt_vif.arlen = '0;   axi_alt_vif.arlock = 1'b0;
    axi_alt_vif.arprot = '0;  axi_alt_vif.arsize = '0;  axi_alt_vif.arvalid = 1'b0;
    axi_alt_vif.arready = 1'b0;
    axi_alt_vif.awaddr = '0;  axi_alt_vif.awburst = '0; axi_alt_vif.awcache = '0;
    axi_alt_vif.awid = '0;    axi_alt_vif.awlen = '0;   axi_alt_vif.awlock = 1'b0;
    axi_alt_vif.awprot = '0;  axi_alt_vif.awsize = '0;  axi_alt_vif.awvalid = 1'b0;
    axi_alt_vif.awready = 1'b0;
    axi_alt_vif.wdata = '0;   axi_alt_vif.wid = '0;     axi_alt_vif.wlast = 1'b0;
    axi_alt_vif.wstrb = '0;   axi_alt_vif.wvalid = 1'b0; axi_alt_vif.wready = 1'b0;
    axi_alt_vif.bid = '0;     axi_alt_vif.bresp = '0;   axi_alt_vif.bvalid = 1'b0;
    axi_alt_vif.bready = 1'b0;
    axi_alt_vif.rdata = '0;   axi_alt_vif.rid = '0;     axi_alt_vif.rlast = 1'b0;
    axi_alt_vif.rresp = '0;   axi_alt_vif.rvalid = 1'b0; axi_alt_vif.rready = 1'b0;
    apb_alt_vif.psel = 1'b0;  apb_alt_vif.penable = 1'b0;
    apb_alt_vif.pwrite = 1'b0; apb_alt_vif.paddr = '0;
    apb_alt_vif.pwdata = '0;  apb_alt_vif.prdata = '0;
    // IP bench master-driven signals idle zeros (slave outputs are driven by
    // the IP bench DUT instances via continuous assign).
    ip_apb_vif.psel = 1'b0;   ip_apb_vif.penable = 1'b0;
    ip_apb_vif.pwrite = 1'b0; ip_apb_vif.paddr = '0; ip_apb_vif.pwdata = '0;
    ip_axi_vif.araddr = '0; ip_axi_vif.arburst = '0; ip_axi_vif.arcache = '0;
    ip_axi_vif.arid = '0; ip_axi_vif.arlen = '0; ip_axi_vif.arlock = 1'b0;
    ip_axi_vif.arprot = '0; ip_axi_vif.arsize = '0;
    ip_axi_vif.arvalid = 1'b0; ip_axi_vif.awaddr = '0;
    ip_axi_vif.awburst = '0; ip_axi_vif.awcache = '0; ip_axi_vif.awid = '0;
    ip_axi_vif.awlen = '0; ip_axi_vif.awlock = 1'b0; ip_axi_vif.awprot = '0;
    ip_axi_vif.awsize = '0; ip_axi_vif.awvalid = 1'b0;
    ip_axi_vif.wdata = '0; ip_axi_vif.wid = '0; ip_axi_vif.wlast = 1'b0;
    ip_axi_vif.wstrb = '0; ip_axi_vif.wvalid = 1'b0;
    ip_axi_vif.bready = 1'b0; ip_axi_vif.rready = 1'b0;
    ip_axi_rom_vif.araddr = '0; ip_axi_rom_vif.arburst = '0;
    ip_axi_rom_vif.arcache = '0; ip_axi_rom_vif.arid = '0;
    ip_axi_rom_vif.arlen = '0; ip_axi_rom_vif.arlock = 1'b0;
    ip_axi_rom_vif.arprot = '0; ip_axi_rom_vif.arsize = '0;
    ip_axi_rom_vif.arvalid = 1'b0; ip_axi_rom_vif.awaddr = '0;
    ip_axi_rom_vif.awburst = '0; ip_axi_rom_vif.awcache = '0;
    ip_axi_rom_vif.awid = '0; ip_axi_rom_vif.awlen = '0;
    ip_axi_rom_vif.awlock = 1'b0; ip_axi_rom_vif.awprot = '0;
    ip_axi_rom_vif.awsize = '0; ip_axi_rom_vif.awvalid = 1'b0;
    ip_axi_rom_vif.wdata = '0; ip_axi_rom_vif.wid = '0;
    ip_axi_rom_vif.wlast = 1'b0; ip_axi_rom_vif.wstrb = '0;
    ip_axi_rom_vif.wvalid = 1'b0; ip_axi_rom_vif.bready = 1'b0;
    ip_axi_rom_vif.rready = 1'b0;
    ip_bridge_axi_vif.araddr = '0; ip_bridge_axi_vif.arburst = '0;
    ip_bridge_axi_vif.arcache = '0; ip_bridge_axi_vif.arid = '0;
    ip_bridge_axi_vif.arlen = '0; ip_bridge_axi_vif.arlock = 1'b0;
    ip_bridge_axi_vif.arprot = '0; ip_bridge_axi_vif.arsize = '0;
    ip_bridge_axi_vif.arvalid = 1'b0; ip_bridge_axi_vif.awaddr = '0;
    ip_bridge_axi_vif.awburst = '0; ip_bridge_axi_vif.awcache = '0;
    ip_bridge_axi_vif.awid = '0; ip_bridge_axi_vif.awlen = '0;
    ip_bridge_axi_vif.awlock = 1'b0; ip_bridge_axi_vif.awprot = '0;
    ip_bridge_axi_vif.awsize = '0; ip_bridge_axi_vif.awvalid = 1'b0;
    ip_bridge_axi_vif.wdata = '0; ip_bridge_axi_vif.wid = '0;
    ip_bridge_axi_vif.wlast = 1'b0; ip_bridge_axi_vif.wstrb = '0;
    ip_bridge_axi_vif.wvalid = 1'b0; ip_bridge_axi_vif.bready = 1'b0;
    ip_bridge_axi_vif.rready = 1'b0;
    // Backdoor pattern for ROM AXI IP bench (row 0 = bytes 01..10)
    u_ip_rom.x_f_spsram_rom.ram0.mem[0][7:0]  = 8'h01;
    u_ip_rom.x_f_spsram_rom.ram1.mem[0][7:0]  = 8'h02;
    u_ip_rom.x_f_spsram_rom.ram2.mem[0][7:0]  = 8'h03;
    u_ip_rom.x_f_spsram_rom.ram3.mem[0][7:0]  = 8'h04;
    u_ip_rom.x_f_spsram_rom.ram4.mem[0][7:0]  = 8'h05;
    u_ip_rom.x_f_spsram_rom.ram5.mem[0][7:0]  = 8'h06;
    u_ip_rom.x_f_spsram_rom.ram6.mem[0][7:0]  = 8'h07;
    u_ip_rom.x_f_spsram_rom.ram7.mem[0][7:0]  = 8'h08;
    u_ip_rom.x_f_spsram_rom.ram8.mem[0][7:0]  = 8'h09;
    u_ip_rom.x_f_spsram_rom.ram9.mem[0][7:0]  = 8'h0a;
    u_ip_rom.x_f_spsram_rom.ram10.mem[0][7:0] = 8'h0b;
    u_ip_rom.x_f_spsram_rom.ram11.mem[0][7:0] = 8'h0c;
    u_ip_rom.x_f_spsram_rom.ram12.mem[0][7:0] = 8'h0d;
    u_ip_rom.x_f_spsram_rom.ram13.mem[0][7:0] = 8'h0e;
    u_ip_rom.x_f_spsram_rom.ram14.mem[0][7:0] = 8'h0f;
    u_ip_rom.x_f_spsram_rom.ram15.mem[0][7:0] = 8'h10;
  end

  // --------------------------------------------------------------------------
  // Probe internal signals into interfaces
  // --------------------------------------------------------------------------
  // AXI (CPU BIU master)
  assign axi_vif.araddr  = dut.biu_pad_araddr;
  assign axi_vif.arburst = dut.biu_pad_arburst;
  assign axi_vif.arcache = dut.biu_pad_arcache;
  assign axi_vif.arid    = dut.biu_pad_arid;
  assign axi_vif.arlen   = dut.biu_pad_arlen;
  assign axi_vif.arlock  = dut.biu_pad_arlock;
  assign axi_vif.arprot  = dut.biu_pad_arprot;
  assign axi_vif.arsize  = dut.biu_pad_arsize;
  assign axi_vif.arvalid = dut.biu_pad_arvalid;
  assign axi_vif.arready = dut.fifo_biu_arready;

  assign axi_vif.awaddr  = dut.biu_pad_awaddr;
  assign axi_vif.awburst = dut.biu_pad_awburst;
  assign axi_vif.awcache = dut.biu_pad_awcache;
  assign axi_vif.awid    = dut.biu_pad_awid;
  assign axi_vif.awlen   = dut.biu_pad_awlen;
  assign axi_vif.awlock  = dut.biu_pad_awlock;
  assign axi_vif.awprot  = dut.biu_pad_awprot;
  assign axi_vif.awsize  = dut.biu_pad_awsize;
  assign axi_vif.awvalid = dut.biu_pad_awvalid;
  assign axi_vif.awready = dut.pad_biu_awready;

  assign axi_vif.wdata   = dut.biu_pad_wdata;
  assign axi_vif.wid     = dut.biu_pad_wid;
  assign axi_vif.wlast   = dut.biu_pad_wlast;
  assign axi_vif.wstrb   = dut.biu_pad_wstrb;
  assign axi_vif.wvalid  = dut.biu_pad_wvalid;
  assign axi_vif.wready  = dut.pad_biu_wready;

  assign axi_vif.bid     = dut.pad_biu_bid;
  assign axi_vif.bresp   = dut.pad_biu_bresp;
  assign axi_vif.bvalid  = dut.pad_biu_bvalid;
  assign axi_vif.bready  = dut.biu_pad_bready;

  assign axi_vif.rdata   = dut.pad_biu_rdata;
  assign axi_vif.rid     = dut.pad_biu_rid;
  assign axi_vif.rlast   = dut.pad_biu_rlast;
  assign axi_vif.rresp   = dut.pad_biu_rresp;
  assign axi_vif.rvalid  = dut.pad_biu_rvalid;
  assign axi_vif.rready  = dut.biu_pad_rready;

  // APB (bridge -> timer PS2)
  assign apb_vif.psel    = dut.psel_s2;
  assign apb_vif.penable = dut.apb_xx_penable;
  assign apb_vif.pwrite  = dut.apb_xx_pwrite;
  assign apb_vif.paddr   = dut.apb_xx_paddr;
  assign apb_vif.pwdata  = dut.apb_xx_pwdata;
  assign apb_vif.prdata  = dut.tim_apb_prdata;

  // IRQ
  assign irq_vif.timer_irq = dut.timer_irq;
  assign irq_vif.xx_intc_vld = dut.xx_intc_vld;
  assign irq_vif.plic_core0_me_int =
    dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.plic_core0_me_int;

  // PLIC context probes for timer sources 18..21 (EV-09). These are passive
  // observation-only probes of C910 PLIC internal state/status signals.
  assign irq_vif.plic_src_pending =
    dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.x_plic_top.x_plic_kid_busif.kid_busif_pending[21:18];
  assign irq_vif.plic_src_active =
    dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.x_plic_top.x_plic_kid_busif.kid_int_active[21:18];
  assign irq_vif.plic_src_enable =
    dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.x_plic_top.hreg_arbx_int_en[21:18];
  assign irq_vif.plic_src_prio[4:0] =
    dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.x_plic_top.x_plic_kid_busif.kid_busif_int_prio[18];
  assign irq_vif.plic_src_prio[9:5] =
    dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.x_plic_top.x_plic_kid_busif.kid_busif_int_prio[19];
  assign irq_vif.plic_src_prio[14:10] =
    dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.x_plic_top.x_plic_kid_busif.kid_busif_int_prio[20];
  assign irq_vif.plic_src_prio[19:15] =
    dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.x_plic_top.x_plic_kid_busif.kid_busif_int_prio[21];
  assign irq_vif.plic_threshold_m =
    dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.x_plic_top.hreg_arbx_prio_mth[4:0];
  assign irq_vif.plic_claim_vld =
    dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.x_plic_top.hreg_kid_claim_vld[21:18];
  assign irq_vif.plic_cmplt_vld =
    dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.x_plic_top.hreg_kid_cmplt_vld[21:18];
  assign irq_vif.plic_mclaim_id =
    dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.x_plic_top.x_plic_hreg_busif.hart_mclaim_flop[0];


  // --------------------------------------------------------------------------
  // Assertions (SVA)
  // --------------------------------------------------------------------------
  axi_protocol_assertions u_axi_sva (
    .clk     (crg_if.clk),
    .rst_n   (crg_if.rst_n),
    .arvalid (axi_vif.arvalid),
    .arready (axi_vif.arready),
    .araddr  (axi_vif.araddr),
    .arlen   (axi_vif.arlen),
    .arsize  (axi_vif.arsize),
    .arburst (axi_vif.arburst),
    .arid    (axi_vif.arid),
    .arprot  (axi_vif.arprot),
    .arcache (axi_vif.arcache),
    .arlock  (axi_vif.arlock),
    .awvalid (axi_vif.awvalid),
    .awready (axi_vif.awready),
    .awaddr  (axi_vif.awaddr),
    .awlen   (axi_vif.awlen),
    .awsize  (axi_vif.awsize),
    .awburst (axi_vif.awburst),
    .awid    (axi_vif.awid),
    .awprot  (axi_vif.awprot),
    .awcache (axi_vif.awcache),
    .awlock  (axi_vif.awlock),
    .wvalid  (axi_vif.wvalid),
    .wready  (axi_vif.wready),
    .wdata   (axi_vif.wdata),
    .wstrb   (axi_vif.wstrb),
    .wlast   (axi_vif.wlast),
    .wid     (axi_vif.wid),
    .bvalid  (axi_vif.bvalid),
    .bready  (axi_vif.bready),
    .bid     (axi_vif.bid),
    .bresp   (axi_vif.bresp),
    .rvalid  (axi_vif.rvalid),
    .rready  (axi_vif.rready),
    .rdata   (axi_vif.rdata),
    .rid     (axi_vif.rid),
    .rlast   (axi_vif.rlast),
    .rresp   (axi_vif.rresp)
  );

  apb_protocol_assertions u_apb_sva (
    .clk     (crg_if.clk),
    .rst_n   (crg_if.rst_n),
    .psel    (apb_vif.psel),
    .penable (apb_vif.penable),
    .pwrite  (apb_vif.pwrite),
    .paddr   (apb_vif.paddr),
    .pwdata  (apb_vif.pwdata),
    .prdata  (apb_vif.prdata)
  );

  // Alternate-interface assertion instances used by checker selftest
  axi_protocol_assertions u_axi_sva_alt (
    .clk     (crg_if.clk),
    .rst_n   (1'b1),
    .arvalid (axi_alt_vif.arvalid),
    .arready (axi_alt_vif.arready),
    .araddr  (axi_alt_vif.araddr),
    .arlen   (axi_alt_vif.arlen),
    .arsize  (axi_alt_vif.arsize),
    .arburst (axi_alt_vif.arburst),
    .arid    (axi_alt_vif.arid),
    .arprot  (axi_alt_vif.arprot),
    .arcache (axi_alt_vif.arcache),
    .arlock  (axi_alt_vif.arlock),
    .awvalid (axi_alt_vif.awvalid),
    .awready (axi_alt_vif.awready),
    .awaddr  (axi_alt_vif.awaddr),
    .awlen   (axi_alt_vif.awlen),
    .awsize  (axi_alt_vif.awsize),
    .awburst (axi_alt_vif.awburst),
    .awid    (axi_alt_vif.awid),
    .awprot  (axi_alt_vif.awprot),
    .awcache (axi_alt_vif.awcache),
    .awlock  (axi_alt_vif.awlock),
    .wvalid  (axi_alt_vif.wvalid),
    .wready  (axi_alt_vif.wready),
    .wdata   (axi_alt_vif.wdata),
    .wstrb   (axi_alt_vif.wstrb),
    .wlast   (axi_alt_vif.wlast),
    .wid     (axi_alt_vif.wid),
    .bvalid  (axi_alt_vif.bvalid),
    .bready  (axi_alt_vif.bready),
    .bid     (axi_alt_vif.bid),
    .bresp   (axi_alt_vif.bresp),
    .rvalid  (axi_alt_vif.rvalid),
    .rready  (axi_alt_vif.rready),
    .rdata   (axi_alt_vif.rdata),
    .rid     (axi_alt_vif.rid),
    .rlast   (axi_alt_vif.rlast),
    .rresp   (axi_alt_vif.rresp)
  );

  apb_protocol_assertions u_apb_sva_alt (
    .clk     (crg_if.clk),
    .rst_n   (1'b1),
    .psel    (apb_alt_vif.psel),
    .penable (apb_alt_vif.penable),
    .pwrite  (apb_alt_vif.pwrite),
    .paddr   (apb_alt_vif.paddr),
    .pwdata  (apb_alt_vif.pwdata),
    .prdata  (apb_alt_vif.prdata)
  );

  reset_assertions u_rst_sva (
    .clk         (crg_if.clk),
    .rst_n       (crg_if.rst_n),
    .timer_irq   (irq_vif.timer_irq),
    .xx_intc_vld (irq_vif.xx_intc_vld),
    .arvalid     (axi_vif.arvalid),
    .awvalid     (axi_vif.awvalid)
  );

  soc_assertions u_soc_sva (
    .clk               (crg_if.clk),
    .rst_n             (crg_if.rst_n),
    .timer_irq         (irq_vif.timer_irq),
    .xx_intc_vld       (irq_vif.xx_intc_vld),
    .plic_core0_me_int (irq_vif.plic_core0_me_int)
  );

  // --------------------------------------------------------------------------
  // Independent IP bench harness (Timer APB + AXI SRAM), reset controlled by
  // ip_ctrl.rst_n (default low so normal SoC tests keep bench idle/disabled).
  // --------------------------------------------------------------------------
  wire [31:0]  ip_timer_prdata;
  wire [3:0]   ip_timer_irq;
  timer u_ip_timer (
    .paddr     (ip_apb_vif.paddr[15:0]),
    .pclk      (crg_if.clk),
    .penable   (ip_apb_vif.penable),
    .prdata    (ip_timer_prdata),
    .presetn   (ip_ctrl.rst_n),
    .psel      (ip_apb_vif.psel),
    .pwdata    (ip_apb_vif.pwdata),
    .pwrite    (ip_apb_vif.pwrite),
    .timer_int (ip_timer_irq)
  );
  assign ip_apb_vif.prdata = ip_timer_prdata;

  wire         ip_sram_arready, ip_sram_awready, ip_sram_wready;
  wire         ip_sram_bvalid, ip_sram_rvalid, ip_sram_rlast;
  wire [7:0]   ip_sram_bid, ip_sram_rid;
  wire [1:0]   ip_sram_bresp, ip_sram_rresp;
  wire [127:0] ip_sram_rdata;
  assign ip_axi_vif.arready = ip_sram_arready;
  assign ip_axi_vif.awready = ip_sram_awready;
  assign ip_axi_vif.wready  = ip_sram_wready;
  assign ip_axi_vif.bid     = ip_sram_bid;
  assign ip_axi_vif.bresp   = ip_sram_bresp;
  assign ip_axi_vif.bvalid  = ip_sram_bvalid;
  assign ip_axi_vif.rid     = ip_sram_rid;
  assign ip_axi_vif.rdata   = ip_sram_rdata;
  assign ip_axi_vif.rlast   = ip_sram_rlast;
  assign ip_axi_vif.rresp   = ip_sram_rresp;
  assign ip_axi_vif.rvalid  = ip_sram_rvalid;

  axi_slave128 u_ip_sram (
    .araddr_s0       (ip_axi_vif.araddr),
    .arburst_s0      (ip_axi_vif.arburst),
    .arcache_s0      (ip_axi_vif.arcache),
    .arid_s0         (ip_axi_vif.arid),
    .arlen_s0        (ip_axi_vif.arlen),
    .arprot_s0       (ip_axi_vif.arprot),
    .arready_s0      (ip_sram_arready),
    .arsize_s0       (ip_axi_vif.arsize),
    .arvalid_s0      (ip_axi_vif.arvalid),
    .awaddr_s0       (ip_axi_vif.awaddr),
    .awburst_s0      (ip_axi_vif.awburst),
    .awcache_s0      (ip_axi_vif.awcache),
    .awid_s0         (ip_axi_vif.awid),
    .awlen_s0        (ip_axi_vif.awlen),
    .awprot_s0       (ip_axi_vif.awprot),
    .awready_s0      (ip_sram_awready),
    .awsize_s0       (ip_axi_vif.awsize),
    .awvalid_s0      (ip_axi_vif.awvalid),
    .bid_s0          (ip_sram_bid),
    .bready_s0       (ip_axi_vif.bready),
    .bresp_s0        (ip_sram_bresp),
    .bvalid_s0       (ip_sram_bvalid),
    .pad_cpu_rst_b   (ip_ctrl.rst_n),
    .pll_core_cpuclk (crg_if.clk),
    .rdata_s0        (ip_sram_rdata),
    .rid_s0          (ip_sram_rid),
    .rlast_s0        (ip_sram_rlast),
    .rready_s0       (ip_axi_vif.rready),
    .rresp_s0        (ip_sram_rresp),
    .rvalid_s0       (ip_sram_rvalid),
    .wdata_s0        (ip_axi_vif.wdata),
    .wid_s0          (ip_axi_vif.wid),
    .wlast_s0        (ip_axi_vif.wlast),
    .wready_s0       (ip_sram_wready),
    .wstrb_s0        (ip_axi_vif.wstrb),
    .wvalid_s0       (ip_axi_vif.wvalid)
  );

  axi_protocol_assertions u_ip_axi_sva (
    .clk     (crg_if.clk),
    .rst_n   (ip_ctrl.rst_n),
    .arvalid (ip_axi_vif.arvalid), .arready (ip_axi_vif.arready),
    .araddr  (ip_axi_vif.araddr),  .arlen   (ip_axi_vif.arlen),
    .arsize  (ip_axi_vif.arsize),  .arburst (ip_axi_vif.arburst),
    .arid    (ip_axi_vif.arid),    .arprot  (ip_axi_vif.arprot),
    .arcache (ip_axi_vif.arcache), .arlock  (ip_axi_vif.arlock),
    .awvalid (ip_axi_vif.awvalid), .awready (ip_axi_vif.awready),
    .awaddr  (ip_axi_vif.awaddr),  .awlen   (ip_axi_vif.awlen),
    .awsize  (ip_axi_vif.awsize),  .awburst (ip_axi_vif.awburst),
    .awid    (ip_axi_vif.awid),    .awprot  (ip_axi_vif.awprot),
    .awcache (ip_axi_vif.awcache), .awlock  (ip_axi_vif.awlock),
    .wvalid  (ip_axi_vif.wvalid),  .wready  (ip_axi_vif.wready),
    .wdata   (ip_axi_vif.wdata),   .wstrb   (ip_axi_vif.wstrb),
    .wlast   (ip_axi_vif.wlast),   .wid     (ip_axi_vif.wid),
    .bvalid  (ip_axi_vif.bvalid),  .bready  (ip_axi_vif.bready),
    .bid     (ip_axi_vif.bid),     .bresp   (ip_axi_vif.bresp),
    .rvalid  (ip_axi_vif.rvalid),  .rready  (ip_axi_vif.rready),
    .rdata   (ip_axi_vif.rdata),   .rid     (ip_axi_vif.rid),
    .rlast   (ip_axi_vif.rlast),   .rresp   (ip_axi_vif.rresp)
  );

  apb_protocol_assertions u_ip_apb_sva (
    .clk     (crg_if.clk),
    .rst_n   (ip_ctrl.rst_n),
    .psel    (ip_apb_vif.psel),    .penable (ip_apb_vif.penable),
    .pwrite  (ip_apb_vif.pwrite),  .paddr   (ip_apb_vif.paddr),
    .pwdata  (ip_apb_vif.pwdata),  .prdata  (ip_apb_vif.prdata)
  );

  // ROM AXI IP bench instance
  wire         ip_rom_arready, ip_rom_awready, ip_rom_wready;
  wire         ip_rom_bvalid, ip_rom_rvalid, ip_rom_rlast;
  wire [7:0]   ip_rom_bid, ip_rom_rid;
  wire [1:0]   ip_rom_bresp, ip_rom_rresp;
  wire [127:0] ip_rom_rdata;
  assign ip_axi_rom_vif.arready = ip_rom_arready;
  assign ip_axi_rom_vif.awready = ip_rom_awready;
  assign ip_axi_rom_vif.wready  = ip_rom_wready;
  assign ip_axi_rom_vif.bid     = ip_rom_bid;
  assign ip_axi_rom_vif.bresp   = ip_rom_bresp;
  assign ip_axi_rom_vif.bvalid  = ip_rom_bvalid;
  assign ip_axi_rom_vif.rid     = ip_rom_rid;
  assign ip_axi_rom_vif.rdata   = ip_rom_rdata;
  assign ip_axi_rom_vif.rlast   = ip_rom_rlast;
  assign ip_axi_rom_vif.rresp   = ip_rom_rresp;
  assign ip_axi_rom_vif.rvalid  = ip_rom_rvalid;

  axi_rom128 u_ip_rom (
    .araddr_s0       (ip_axi_rom_vif.araddr),
    .arburst_s0      (ip_axi_rom_vif.arburst),
    .arcache_s0      (ip_axi_rom_vif.arcache),
    .arid_s0         (ip_axi_rom_vif.arid),
    .arlen_s0        (ip_axi_rom_vif.arlen),
    .arprot_s0       (ip_axi_rom_vif.arprot),
    .arready_s0      (ip_rom_arready),
    .arsize_s0       (ip_axi_rom_vif.arsize),
    .arvalid_s0      (ip_axi_rom_vif.arvalid),
    .awaddr_s0       (ip_axi_rom_vif.awaddr),
    .awburst_s0      (ip_axi_rom_vif.awburst),
    .awcache_s0      (ip_axi_rom_vif.awcache),
    .awid_s0         (ip_axi_rom_vif.awid),
    .awlen_s0        (ip_axi_rom_vif.awlen),
    .awprot_s0       (ip_axi_rom_vif.awprot),
    .awready_s0      (ip_rom_awready),
    .awsize_s0       (ip_axi_rom_vif.awsize),
    .awvalid_s0      (ip_axi_rom_vif.awvalid),
    .bid_s0          (ip_rom_bid),
    .bready_s0       (ip_axi_rom_vif.bready),
    .bresp_s0        (ip_rom_bresp),
    .bvalid_s0       (ip_rom_bvalid),
    .pad_cpu_rst_b   (ip_ctrl.rst_n),
    .pll_core_cpuclk (crg_if.clk),
    .rdata_s0        (ip_rom_rdata),
    .rid_s0          (ip_rom_rid),
    .rlast_s0        (ip_rom_rlast),
    .rready_s0       (ip_axi_rom_vif.rready),
    .rresp_s0        (ip_rom_rresp),
    .rvalid_s0       (ip_rom_rvalid),
    .wdata_s0        (ip_axi_rom_vif.wdata),
    .wid_s0          (ip_axi_rom_vif.wid),
    .wlast_s0        (ip_axi_rom_vif.wlast),
    .wready_s0       (ip_rom_wready),
    .wstrb_s0        (ip_axi_rom_vif.wstrb),
    .wvalid_s0       (ip_axi_rom_vif.wvalid)
  );

  // Bridge/subsystem bench harness (AXI -> AHB -> APB -> timer)
  bridge_bench_harness u_bridge_bench (
    .bus_axi (ip_bridge_axi_vif),
    .bus_apb (ip_bridge_apb_vif),
    .clk     (crg_if.clk),
    .rst_n   (ip_ctrl.rst_n)
  );

  apb_protocol_assertions u_ip_bridge_apb_sva (
    .clk     (crg_if.clk),
    .rst_n   (ip_ctrl.rst_n),
    .psel    (ip_bridge_apb_vif.psel),
    .penable (ip_bridge_apb_vif.penable),
    .pwrite  (ip_bridge_apb_vif.pwrite),
    .paddr   (ip_bridge_apb_vif.paddr),
    .pwdata  (ip_bridge_apb_vif.pwdata),
    .prdata  (ip_bridge_apb_vif.prdata)
  );

  axi_protocol_assertions u_ip_rom_axi_sva (
    .clk     (crg_if.clk),
    .rst_n   (ip_ctrl.rst_n),
    .arvalid (ip_axi_rom_vif.arvalid), .arready (ip_axi_rom_vif.arready),
    .araddr  (ip_axi_rom_vif.araddr),  .arlen   (ip_axi_rom_vif.arlen),
    .arsize  (ip_axi_rom_vif.arsize),  .arburst (ip_axi_rom_vif.arburst),
    .arid    (ip_axi_rom_vif.arid),    .arprot  (ip_axi_rom_vif.arprot),
    .arcache (ip_axi_rom_vif.arcache), .arlock  (ip_axi_rom_vif.arlock),
    .awvalid (ip_axi_rom_vif.awvalid), .awready (ip_axi_rom_vif.awready),
    .awaddr  (ip_axi_rom_vif.awaddr),  .awlen   (ip_axi_rom_vif.awlen),
    .awsize  (ip_axi_rom_vif.awsize),  .awburst (ip_axi_rom_vif.awburst),
    .awid    (ip_axi_rom_vif.awid),    .awprot  (ip_axi_rom_vif.awprot),
    .awcache (ip_axi_rom_vif.awcache), .awlock  (ip_axi_rom_vif.awlock),
    .wvalid  (ip_axi_rom_vif.wvalid),  .wready  (ip_axi_rom_vif.wready),
    .wdata   (ip_axi_rom_vif.wdata),   .wstrb   (ip_axi_rom_vif.wstrb),
    .wlast   (ip_axi_rom_vif.wlast),   .wid     (ip_axi_rom_vif.wid),
    .bvalid  (ip_axi_rom_vif.bvalid),  .bready  (ip_axi_rom_vif.bready),
    .bid     (ip_axi_rom_vif.bid),     .bresp   (ip_axi_rom_vif.bresp),
    .rvalid  (ip_axi_rom_vif.rvalid),  .rready  (ip_axi_rom_vif.rready),
    .rdata   (ip_axi_rom_vif.rdata),   .rid     (ip_axi_rom_vif.rid),
    .rlast   (ip_axi_rom_vif.rlast),   .rresp   (ip_axi_rom_vif.rresp)
  );

  // --------------------------------------------------------------------------
  // Backdoor firmware loading (inst.pat -> ROM, data.pat -> SRAM)
  // --------------------------------------------------------------------------
  reg [31:0] mem_inst_temp [65536];
  reg [31:0] mem_data_temp [65536];
  reg [8*256-1:0] inst_pat_file;
  reg [8*256-1:0] data_pat_file;
  integer i;
  integer j;

  initial begin
    if (!$value$plusargs("INST_PAT=%s", inst_pat_file))
      inst_pat_file = "../../sw/build/inst.pat";
    if (!$value$plusargs("DATA_PAT=%s", data_pat_file))
      data_pat_file = "../../sw/build/data.pat";

    $display("********* UVM TB: Init Program *********");
    for (i = 0; i < 32'h20000; i = i + 1) begin
      dut.x_axi_rom128.x_f_spsram_rom.ram0.mem[i][7:0] = 8'h0;
      dut.x_axi_rom128.x_f_spsram_rom.ram1.mem[i][7:0] = 8'h0;
      dut.x_axi_rom128.x_f_spsram_rom.ram2.mem[i][7:0] = 8'h0;
      dut.x_axi_rom128.x_f_spsram_rom.ram3.mem[i][7:0] = 8'h0;
      dut.x_axi_rom128.x_f_spsram_rom.ram4.mem[i][7:0] = 8'h0;
      dut.x_axi_rom128.x_f_spsram_rom.ram5.mem[i][7:0] = 8'h0;
      dut.x_axi_rom128.x_f_spsram_rom.ram6.mem[i][7:0] = 8'h0;
      dut.x_axi_rom128.x_f_spsram_rom.ram7.mem[i][7:0] = 8'h0;
      dut.x_axi_rom128.x_f_spsram_rom.ram8.mem[i][7:0] = 8'h0;
      dut.x_axi_rom128.x_f_spsram_rom.ram9.mem[i][7:0] = 8'h0;
      dut.x_axi_rom128.x_f_spsram_rom.ram10.mem[i][7:0] = 8'h0;
      dut.x_axi_rom128.x_f_spsram_rom.ram11.mem[i][7:0] = 8'h0;
      dut.x_axi_rom128.x_f_spsram_rom.ram12.mem[i][7:0] = 8'h0;
      dut.x_axi_rom128.x_f_spsram_rom.ram13.mem[i][7:0] = 8'h0;
      dut.x_axi_rom128.x_f_spsram_rom.ram14.mem[i][7:0] = 8'h0;
      dut.x_axi_rom128.x_f_spsram_rom.ram15.mem[i][7:0] = 8'h0;

      dut.x_axi_sram128.x_f_spsram_large.ram0.mem[i][7:0] = 8'h0;
      dut.x_axi_sram128.x_f_spsram_large.ram1.mem[i][7:0] = 8'h0;
      dut.x_axi_sram128.x_f_spsram_large.ram2.mem[i][7:0] = 8'h0;
      dut.x_axi_sram128.x_f_spsram_large.ram3.mem[i][7:0] = 8'h0;
      dut.x_axi_sram128.x_f_spsram_large.ram4.mem[i][7:0] = 8'h0;
      dut.x_axi_sram128.x_f_spsram_large.ram5.mem[i][7:0] = 8'h0;
      dut.x_axi_sram128.x_f_spsram_large.ram6.mem[i][7:0] = 8'h0;
      dut.x_axi_sram128.x_f_spsram_large.ram7.mem[i][7:0] = 8'h0;
      dut.x_axi_sram128.x_f_spsram_large.ram8.mem[i][7:0] = 8'h0;
      dut.x_axi_sram128.x_f_spsram_large.ram9.mem[i][7:0] = 8'h0;
      dut.x_axi_sram128.x_f_spsram_large.ram10.mem[i][7:0] = 8'h0;
      dut.x_axi_sram128.x_f_spsram_large.ram11.mem[i][7:0] = 8'h0;
      dut.x_axi_sram128.x_f_spsram_large.ram12.mem[i][7:0] = 8'h0;
      dut.x_axi_sram128.x_f_spsram_large.ram13.mem[i][7:0] = 8'h0;
      dut.x_axi_sram128.x_f_spsram_large.ram14.mem[i][7:0] = 8'h0;
      dut.x_axi_sram128.x_f_spsram_large.ram15.mem[i][7:0] = 8'h0;
    end

    for (i = 0; i < 65536; i = i + 1) begin
      mem_inst_temp[i] = 32'h0;
      mem_data_temp[i] = 32'h0;
    end
    $readmemh(inst_pat_file, mem_inst_temp);
    $readmemh(data_pat_file, mem_data_temp);

    // inst.pat -> ROM rows 0..0x3fff
    i = 0;
    for (j = 0; i < 32'h4000; i = j/4) begin
      dut.x_axi_rom128.x_f_spsram_rom.ram0.mem[i][7:0]  = mem_inst_temp[j][31:24];
      dut.x_axi_rom128.x_f_spsram_rom.ram1.mem[i][7:0]  = mem_inst_temp[j][23:16];
      dut.x_axi_rom128.x_f_spsram_rom.ram2.mem[i][7:0]  = mem_inst_temp[j][15: 8];
      dut.x_axi_rom128.x_f_spsram_rom.ram3.mem[i][7:0]  = mem_inst_temp[j][ 7: 0];
      j = j + 1;
      dut.x_axi_rom128.x_f_spsram_rom.ram4.mem[i][7:0]  = mem_inst_temp[j][31:24];
      dut.x_axi_rom128.x_f_spsram_rom.ram5.mem[i][7:0]  = mem_inst_temp[j][23:16];
      dut.x_axi_rom128.x_f_spsram_rom.ram6.mem[i][7:0]  = mem_inst_temp[j][15: 8];
      dut.x_axi_rom128.x_f_spsram_rom.ram7.mem[i][7:0]  = mem_inst_temp[j][ 7: 0];
      j = j + 1;
      dut.x_axi_rom128.x_f_spsram_rom.ram8.mem[i][7:0]  = mem_inst_temp[j][31:24];
      dut.x_axi_rom128.x_f_spsram_rom.ram9.mem[i][7:0]  = mem_inst_temp[j][23:16];
      dut.x_axi_rom128.x_f_spsram_rom.ram10.mem[i][7:0] = mem_inst_temp[j][15: 8];
      dut.x_axi_rom128.x_f_spsram_rom.ram11.mem[i][7:0] = mem_inst_temp[j][ 7: 0];
      j = j + 1;
      dut.x_axi_rom128.x_f_spsram_rom.ram12.mem[i][7:0] = mem_inst_temp[j][31:24];
      dut.x_axi_rom128.x_f_spsram_rom.ram13.mem[i][7:0] = mem_inst_temp[j][23:16];
      dut.x_axi_rom128.x_f_spsram_rom.ram14.mem[i][7:0] = mem_inst_temp[j][15: 8];
      dut.x_axi_rom128.x_f_spsram_rom.ram15.mem[i][7:0] = mem_inst_temp[j][ 7: 0];
      j = j + 1;
    end

    // data.pat -> SRAM rows starting at 0x4000 (byte address 0x40000)
    i = 0;
    for (j = 0; i < 32'h4000; i = j/4) begin
      dut.x_axi_sram128.x_f_spsram_large.ram0.mem[i + 32'h4000][7:0]  = mem_data_temp[j][31:24];
      dut.x_axi_sram128.x_f_spsram_large.ram1.mem[i + 32'h4000][7:0]  = mem_data_temp[j][23:16];
      dut.x_axi_sram128.x_f_spsram_large.ram2.mem[i + 32'h4000][7:0]  = mem_data_temp[j][15: 8];
      dut.x_axi_sram128.x_f_spsram_large.ram3.mem[i + 32'h4000][7:0]  = mem_data_temp[j][ 7: 0];
      j = j + 1;
      dut.x_axi_sram128.x_f_spsram_large.ram4.mem[i + 32'h4000][7:0]  = mem_data_temp[j][31:24];
      dut.x_axi_sram128.x_f_spsram_large.ram5.mem[i + 32'h4000][7:0]  = mem_data_temp[j][23:16];
      dut.x_axi_sram128.x_f_spsram_large.ram6.mem[i + 32'h4000][7:0]  = mem_data_temp[j][15: 8];
      dut.x_axi_sram128.x_f_spsram_large.ram7.mem[i + 32'h4000][7:0]  = mem_data_temp[j][ 7: 0];
      j = j + 1;
      dut.x_axi_sram128.x_f_spsram_large.ram8.mem[i + 32'h4000][7:0]  = mem_data_temp[j][31:24];
      dut.x_axi_sram128.x_f_spsram_large.ram9.mem[i + 32'h4000][7:0]  = mem_data_temp[j][23:16];
      dut.x_axi_sram128.x_f_spsram_large.ram10.mem[i + 32'h4000][7:0] = mem_data_temp[j][15: 8];
      dut.x_axi_sram128.x_f_spsram_large.ram11.mem[i + 32'h4000][7:0] = mem_data_temp[j][ 7: 0];
      j = j + 1;
      dut.x_axi_sram128.x_f_spsram_large.ram12.mem[i + 32'h4000][7:0] = mem_data_temp[j][31:24];
      dut.x_axi_sram128.x_f_spsram_large.ram13.mem[i + 32'h4000][7:0] = mem_data_temp[j][23:16];
      dut.x_axi_sram128.x_f_spsram_large.ram14.mem[i + 32'h4000][7:0] = mem_data_temp[j][15: 8];
      dut.x_axi_sram128.x_f_spsram_large.ram15.mem[i + 32'h4000][7:0] = mem_data_temp[j][ 7: 0];
      j = j + 1;
    end
  end

  // --------------------------------------------------------------------------
  // Simulation-time watchdog: exits with fatal error if max simulation time
  // is exceeded (clock-stop cases are additionally bounded by runner timeout)
  // --------------------------------------------------------------------------
  integer max_sim_ns;
  initial begin
    if (!$value$plusargs("MAX_SIM_NS=%d", max_sim_ns))
      max_sim_ns = 20000000; // default 20 ms (2,000,000 cycles at 100 MHz)
    #(max_sim_ns);
    $display("FATAL: simulation-time watchdog expired at %0t (MAX_SIM_NS=%0d)",
             $time, max_sim_ns);
    $fatal(1, "Simulation-time watchdog expired");
  end

  // --------------------------------------------------------------------------
  // Optional FSDB waveform dump (+DUMP)
  // --------------------------------------------------------------------------
  initial begin
    if ($test$plusargs("DUMP")) begin
      $fsdbDumpfile("wave.fsdb");
      $fsdbDumpvars(0, tb_top);
    end
  end

  // --------------------------------------------------------------------------
  // UVM startup
  // --------------------------------------------------------------------------
  initial begin
    // Explicit test-level bindings only (no wildcard); base_test binds each
    // interface into its typed owner cfg before building the env/agents.
    uvm_config_db#(virtual clk_rst_if)::set(null, "uvm_test_top", "clk_rst_vif", crg_if);
    uvm_config_db#(virtual axi_if)::set(null, "uvm_test_top", "axi_vif", axi_vif);
    uvm_config_db#(virtual axi_if)::set(null, "uvm_test_top", "axi_vif_alt", axi_alt_vif);
    uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top", "apb_vif", apb_vif);
    uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top", "apb_vif_alt", apb_alt_vif);
    uvm_config_db#(virtual irq_if)::set(null, "uvm_test_top", "irq_vif", irq_vif);
    uvm_config_db#(virtual ip_ctrl_if)::set(null, "uvm_test_top", "ip_ctrl_vif", ip_ctrl);
    uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top", "ip_apb_vif", ip_apb_vif);
    uvm_config_db#(virtual axi_if)::set(null, "uvm_test_top", "ip_axi_vif", ip_axi_vif);
    uvm_config_db#(virtual axi_if)::set(null, "uvm_test_top", "ip_axi_rom_vif", ip_axi_rom_vif);
    uvm_config_db#(virtual axi_if)::set(null, "uvm_test_top", "ip_bridge_axi_vif", ip_bridge_axi_vif);
    uvm_config_db#(virtual apb_if)::set(null, "uvm_test_top", "ip_bridge_apb_vif", ip_bridge_apb_vif);
    run_test();
  end

endmodule
