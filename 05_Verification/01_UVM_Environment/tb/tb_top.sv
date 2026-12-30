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
  apb_if     apb_vif(.clk(crg_if.clk), .rst_n(crg_if.rst_n));
  irq_if     irq_vif(.clk(crg_if.clk), .rst_n(crg_if.rst_n));
  status_if  sts_vif(.clk(crg_if.clk), .rst_n(crg_if.rst_n));

  // --------------------------------------------------------------------------
  // DUT
  // --------------------------------------------------------------------------
  soc_top dut (
    .i_pad_clk   (crg_if.clk),
    .i_pad_rst_b (crg_if.rst_n)
  );

  // --------------------------------------------------------------------------
  // Clock generation (100 MHz)
  // --------------------------------------------------------------------------
  initial begin
    crg_if.clk = 1'b0;
    forever #5 crg_if.clk = ~crg_if.clk;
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

  // Status (C910 writeback data -> crt0 __exit / __fail magic)
  assign sts_vif.wb0 = dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.
                       x_ct_top_0.x_ct_core.x_ct_iu_top.x_ct_iu_rbus.rbus_pipe0_wb_data[63:0];
  assign sts_vif.wb1 = dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.
                       x_ct_top_0.x_ct_core.x_ct_iu_top.x_ct_iu_rbus.rbus_pipe1_wb_data[63:0];
  assign sts_vif.wb2 = dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.
                       x_ct_top_0.x_ct_core.x_ct_lsu_top.x_ct_lsu_ld_wb.ld_wb_preg_data_sign_extend[63:0];

  always @(posedge crg_if.clk or negedge crg_if.rst_n) begin
    if (!crg_if.rst_n) begin
      sts_vif.pass_detect <= 1'b0;
      sts_vif.fail_detect <= 1'b0;
      sts_vif.cycle_count <= 32'h0;
    end else begin
      sts_vif.cycle_count <= sts_vif.cycle_count + 1'b1;
      if (sts_vif.wb0 == SOC_PASS_MAGIC || sts_vif.wb1 == SOC_PASS_MAGIC ||
          sts_vif.wb2 == SOC_PASS_MAGIC)
        sts_vif.pass_detect <= 1'b1;
      if (sts_vif.wb0 == SOC_FAIL_MAGIC || sts_vif.wb1 == SOC_FAIL_MAGIC ||
          sts_vif.wb2 == SOC_FAIL_MAGIC)
        sts_vif.fail_detect <= 1'b1;
    end
  end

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
    .awvalid (axi_vif.awvalid),
    .awready (axi_vif.awready),
    .awaddr  (axi_vif.awaddr),
    .awlen   (axi_vif.awlen),
    .awsize  (axi_vif.awsize),
    .awburst (axi_vif.awburst),
    .wvalid  (axi_vif.wvalid),
    .wready  (axi_vif.wready),
    .wlast   (axi_vif.wlast),
    .wstrb   (axi_vif.wstrb),
    .bvalid  (axi_vif.bvalid),
    .bready  (axi_vif.bready),
    .bresp   (axi_vif.bresp),
    .rvalid  (axi_vif.rvalid),
    .rready  (axi_vif.rready),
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
    uvm_config_db#(virtual clk_rst_if)::set(null, "*", "clk_rst_vif", crg_if);
    uvm_config_db#(virtual axi_if)::set(null, "*", "axi_vif", axi_vif);
    uvm_config_db#(virtual apb_if)::set(null, "*", "apb_vif", apb_vif);
    uvm_config_db#(virtual irq_if)::set(null, "*", "irq_vif", irq_vif);
    uvm_config_db#(virtual status_if)::set(null, "*", "status_vif", sts_vif);
    run_test();
  end

endmodule
