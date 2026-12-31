// ============================================================================
// Minimal SoC testbench
//   - drives clock / reset into soc_top
//   - loads inst.pat into the AXI ROM model and data.pat into the AXI SRAM
//   - watches C910 writeback data for the crt0 __exit / __fail magic values
// ============================================================================
`timescale 1ns/100ps

module tb_min;

  // --------------------------------------------------------------------------
  // clock & reset
  // --------------------------------------------------------------------------
  reg clk;
  reg rst_b;

  initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;      // 100 MHz
  end

  initial begin
    rst_b = 1'b0;
    #200;
    rst_b = 1'b1;
  end

  // --------------------------------------------------------------------------
  // DUT
  // --------------------------------------------------------------------------
  soc_top dut (
    .i_pad_clk   (clk),
    .i_pad_rst_b (rst_b)
  );

  // --------------------------------------------------------------------------
  // memory image loading (backdoor into the ROM / SRAM models)
  // --------------------------------------------------------------------------
  reg [31:0] mem_inst_temp [65536];
  reg [31:0] mem_data_temp [65536];
  reg [8*256-1:0] inst_pat_file;
  reg [8*256-1:0] data_pat_file;
  integer i;
  integer j;

  initial begin
    if (!$value$plusargs("INST_PAT=%s", inst_pat_file))
      inst_pat_file = "inst.pat";
    if (!$value$plusargs("DATA_PAT=%s", data_pat_file))
      data_pat_file = "data.pat";

    $display("********* Init Program *********");
    $display("********* Wipe memory to 0 *********");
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

    $display("********* Read program *********");
    $readmemh(inst_pat_file, mem_inst_temp);
    $readmemh(data_pat_file, mem_data_temp);

    $display("********* Load program to ROM *********");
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

    $display("********* Load data to SRAM *********");
    // data.pat corresponds to byte address 0x40000; axi_slave128 indexes the
    // RAM by address[24:4], so SRAM row 0x4000 == byte address 0x40000.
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
  // C910 writeback data snooping (same mechanism as T-Head smart tb.v)
  // --------------------------------------------------------------------------
  reg [63:0] value0;
  reg [63:0] value1;
  reg [63:0] value2;

  always @(posedge clk) begin
    value0 <= dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.
              x_ct_top_0.x_ct_core.x_ct_iu_top.x_ct_iu_rbus.rbus_pipe0_wb_data[63:0];
    value1 <= dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.
              x_ct_top_0.x_ct_core.x_ct_iu_top.x_ct_iu_rbus.rbus_pipe1_wb_data[63:0];
    value2 <= dut.x_cpu_sub_system_axi.x_rv_integration_platform.x_cpu_top.
              x_ct_top_0.x_ct_core.x_ct_lsu_top.x_ct_lsu_ld_wb.ld_wb_preg_data_sign_extend[63:0];
  end

  integer FILE;
  integer cycles;
  reg     done;

  initial begin
    cycles = 0;
    done   = 1'b0;
  end

  always @(posedge clk) begin
    if (!done) begin
      if (!rst_b)
        cycles <= 0;
      else begin
        cycles <= cycles + 1;
        if (value0 == 64'h444333222 || value1 == 64'h444333222 ||
            value2 == 64'h444333222) begin
          $display("**********************************************");
          $display("*    simulation finished successfully        *");
          $display("**********************************************");
          $display("    cycles = %0d", cycles);
          FILE = $fopen("run_case.report", "w");
          $fwrite(FILE, "TEST PASS\n");
          $fclose(FILE);
          done = 1'b1;
          #10;
          $finish;
        end
        else if (value0 == 64'h2382348720 || value1 == 64'h2382348720 ||
                 value2 == 64'h2382348720) begin
          $display("**********************************************");
          $display("*    simulation finished with error          *");
          $display("**********************************************");
          $display("    cycles = %0d", cycles);
          FILE = $fopen("run_case.report", "w");
          $fwrite(FILE, "TEST FAIL\n");
          $fclose(FILE);
          done = 1'b1;
          #10;
          $finish;
        end
        else if (cycles > 200000) begin
          $display("**********************************************");
          $display("*   TIMEOUT: no PASS/FAIL in 200000 cycles   *");
          $display("**********************************************");
          FILE = $fopen("run_case.report", "w");
          $fwrite(FILE, "TEST FAIL\n");
          $fclose(FILE);
          done = 1'b1;
          #10;
          $finish;
        end
      end
    end
  end

  // --------------------------------------------------------------------------
  // waveform dump: run with +DUMP to generate wave.fsdb (Verdi FSDB)
  // --------------------------------------------------------------------------
  initial begin
    if ($test$plusargs("DUMP")) begin
      $fsdbDumpfile("wave.fsdb");
      $fsdbDumpvars(0, tb_min);
    end
  end

endmodule
