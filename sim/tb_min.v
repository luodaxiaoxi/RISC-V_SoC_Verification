// ============================================================================
// Minimal SoC testbench
//   - drives clock / reset into soc_top
//   - loads inst.pat into the AXI ROM model and data.pat into the AXI SRAM
//   - configures the PS3 completion mailbox and watches its completion write
//     (magic/test_id/epoch/status) for PASS/FAIL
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
  // Completion mailbox configuration (EV-06) - same defaults as UVM tb_top
  // --------------------------------------------------------------------------
  integer sw_test_id;
  integer sw_scenario;
  integer sw_seed;
  initial begin
    if (!$value$plusargs("SW_TEST_ID=%d", sw_test_id)) sw_test_id = 1;
    if (!$value$plusargs("SW_SCENARIO=%d", sw_scenario)) sw_scenario = 0;
    if (!$value$plusargs("SW_SEED=%d", sw_seed)) sw_seed = 0;
    dut.x_mailbox.cfg_word = {sw_test_id[7:0], 8'd1, sw_scenario[7:0], 8'hA5};
    dut.x_mailbox.cfg_seed = sw_seed;
  end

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
  // Completion mailbox monitor (APB PS3 write @ 0x1001_6000 + 0x00)
  // --------------------------------------------------------------------------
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
        if (dut.psel_s3 && dut.apb_xx_penable && dut.apb_xx_pwrite &&
            (dut.apb_xx_paddr[7:2] == 6'd0)) begin
          if (dut.apb_xx_pwdata[31:28] == 4'hC &&
              dut.apb_xx_pwdata[3:0] == 4'h1 &&
              dut.apb_xx_pwdata[11:4] == 8'h5A) begin
            $display("**********************************************");
            $display("*    simulation finished successfully        *");
            $display("**********************************************");
            $display("    cycles = %0d completion=0x%08h", cycles, dut.apb_xx_pwdata);
            FILE = $fopen("run_case.report", "w");
            $fwrite(FILE, "TEST PASS\n");
            $fclose(FILE);
            done = 1'b1;
            #10;
            $finish;
          end
          else if (dut.apb_xx_pwdata[31:28] == 4'hC &&
                   dut.apb_xx_pwdata[3:0] == 4'h1 &&
                   dut.apb_xx_pwdata[11:4] == 8'hA5) begin
            $display("**********************************************");
            $display("*    simulation finished with error          *");
            $display("**********************************************");
            $display("    cycles = %0d completion=0x%08h", cycles, dut.apb_xx_pwdata);
            FILE = $fopen("run_case.report", "w");
            $fwrite(FILE, "TEST FAIL\n");
            $fclose(FILE);
            done = 1'b1;
            #10;
            $finish;
          end
          else begin
            $display("**********************************************");
            $display("*  malformed completion word 0x%08h  *", dut.apb_xx_pwdata);
            $display("**********************************************");
            FILE = $fopen("run_case.report", "w");
            $fwrite(FILE, "TEST FAIL\n");
            $fclose(FILE);
            done = 1'b1;
            #10;
            $finish;
          end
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
