// ============================================================================
// SRAM access sequences
//   - sram_rw_axi_seq / sram_burst_axi_seq : active AXI master sequences used
//     ONLY by the standalone SRAM AXI IP bench (EV-10). SoC tests use C
//     firmware as the bus master and passive monitoring.
//   - sram_check_vseq : virtual sequence used by memory_test in the SoC TB.
// ============================================================================
class sram_rw_axi_seq extends uvm_sequence #(axi_item);
  `uvm_object_utils(sram_rw_axi_seq)

  bit [39:0] base_addr = 40'h0004_0000;
  int unsigned num_beats = 4;      // number of 16-byte beats
  int unsigned errors = 0;

  function new(string name = "sram_rw_axi_seq");
    super.new(name);
  endfunction

  function bit [127:0] pattern(int unsigned i);
    return {4{32'hA5A5_0000 | (i & 32'hffff)}};
  endfunction

  virtual task body();
    bit [127:0] exp_data[$];
    errors = 0;
    for (int unsigned i = 0; i < num_beats; i++) begin
      axi_item wr = axi_item::type_id::create("wr");
      bit [127:0] d = pattern(i);
      exp_data.push_back(d);
      start_item(wr);
      wr.dir   = AXI_WRITE;
      // 16-byte aligned beat address; SIZE=4 (16 bytes), full WSTRB
      wr.addr  = base_addr + (i * 16);
      wr.id    = 8'h10 + i[7:0];
      wr.len   = 0;
      wr.size  = 3'd4;
      wr.burst = 2'b01;
      wr.prot  = 3'b000;
      wr.cache = 4'b0000;
      wr.lock  = 1'b0;
      wr.data.push_back(d);
      wr.strb.push_back(16'hffff);
      // exercise AW/W decoupling with a small gap on some beats
      wr.aw_to_w_delay_cycles = i % 2;
      finish_item(wr);
      if (!wr.complete)
        `uvm_error("SRAM_SEQ", $sformatf("write beat %0d not completed", i))
    end
    for (int unsigned i = 0; i < num_beats; i++) begin
      axi_item rd = axi_item::type_id::create("rd");
      start_item(rd);
      rd.dir   = AXI_READ;
      rd.addr  = base_addr + (i * 16);
      rd.id    = 8'h10 + i[7:0];
      rd.len   = 0;
      rd.size  = 3'd4;
      rd.burst = 2'b01;
      rd.prot  = 3'b000;
      rd.cache = 4'b0000;
      rd.lock  = 1'b0;
      finish_item(rd);
      if (!rd.complete || rd.data.size() != 1 ||
          rd.data[0] !== exp_data[i]) begin
        errors++;
        `uvm_error("SRAM_SEQ", $sformatf(
          "read mismatch beat %0d addr=0x%0h got=0x%032h exp=0x%032h",
          i, rd.addr, (rd.data.size() > 0) ? rd.data[0] : 128'hx, exp_data[i]))
      end
    end
  endtask
endclass

class sram_burst_axi_seq extends uvm_sequence #(axi_item);
  `uvm_object_utils(sram_burst_axi_seq)

  bit [39:0] base_addr = 40'h0004_1000;
  int unsigned errors = 0;

  function new(string name = "sram_burst_axi_seq");
    super.new(name);
  endfunction

  virtual task body();
    axi_item wr, rd;
    bit [127:0] d0 = 128'h1111_2222_3333_4444_5555_6666_7777_8888;
    bit [127:0] d1 = 128'h9999_aaaa_bbbb_cccc_dddd_eeee_ffff_0001;
    errors = 0;
    wr = axi_item::type_id::create("wr_burst");
    start_item(wr);
    wr.dir   = AXI_WRITE;
    wr.addr  = base_addr;
    wr.id    = 8'h20;
    wr.len   = 1;
    wr.size  = 3'd4;
    wr.burst = 2'b01;
    wr.prot  = 3'b000;
    wr.cache = 4'b0000;
    wr.lock  = 1'b0;
    wr.data.push_back(d0);
    wr.data.push_back(d1);
    wr.strb.push_back(16'hffff);
    wr.strb.push_back(16'hffff);
    wr.aw_to_w_delay_cycles = 2;
    finish_item(wr);
    if (!wr.complete || wr.resp != 2'b00) begin
      errors++;
      `uvm_error("SRAM_SEQ", "burst write did not complete with OKAY")
    end

    rd = axi_item::type_id::create("rd_burst");
    start_item(rd);
    rd.dir   = AXI_READ;
    rd.addr  = base_addr;
    rd.id    = 8'h20;
    rd.len   = 1;
    rd.size  = 3'd4;
    rd.burst = 2'b01;
    rd.prot  = 3'b000;
    rd.cache = 4'b0000;
    rd.lock  = 1'b0;
    finish_item(rd);
    if (!rd.complete || rd.data.size() != 2 ||
        rd.data[0] !== d0 || rd.data[1] !== d1) begin
      errors++;
      `uvm_error("SRAM_SEQ", "burst read-back mismatch")
    end
  endtask
endclass

class sram_check_vseq extends soc_smoke_vseq;
  `uvm_object_utils(sram_check_vseq)

  function new(string name = "sram_check_vseq");
    super.new(name);
  endfunction

  virtual task body();
    bit pass;
    run_reset(reset_hold_cycles);
    wait_fw_done(pass);
    wait_cycles(10);
    if ((p_sequencer.cfg.state.axi_sram_read_cnt +
         p_sequencer.cfg.state.axi_sram_write_cnt) == 0)
      `uvm_error("MEM_VSEQ", $sformatf("No SRAM access observed on AXI (rd=%0d wr=%0d)",
                 p_sequencer.cfg.state.axi_sram_read_cnt,
                 p_sequencer.cfg.state.axi_sram_write_cnt))
  endtask
endclass
