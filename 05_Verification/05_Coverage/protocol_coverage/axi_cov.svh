// ============================================================================
// AXI protocol functional coverage
// ============================================================================
class axi_cov extends uvm_object;
  `uvm_object_utils(axi_cov)

  covergroup cg_axi with function sample(axi_dir_e dir, soc_region_e region,
                                         bit [1:0] burst, bit [2:0] size,
                                         bit [7:0] len, bit [1:0] resp);
    option.per_instance = 1;
    cp_dir: coverpoint dir {
      bins rd = {AXI_READ};
      bins wr = {AXI_WRITE};
    }
    cp_region: coverpoint region {
      bins rom  = {SOC_REGION_ROM};
      bins sram = {SOC_REGION_SRAM};
      bins apb  = {SOC_REGION_APB};
      bins err  = {SOC_REGION_ERR};
    }
    cp_burst: coverpoint burst {
      bins fixed = {2'b00};
      bins incr  = {2'b01};
      bins wrap  = {2'b10};
    }
    cp_size: coverpoint size {
      bins b1  = {3'd0};
      bins b2  = {3'd1};
      bins b4  = {3'd2};
      bins b8  = {3'd3};
      bins b16 = {3'd4};
    }
    cp_len: coverpoint len {
      bins single   = {8'd0};
      bins len_1_3  = {[8'd1:8'd3]};
      bins len_4_15 = {[8'd4:8'd15]};
      bins len_16_255 = {[8'd16:8'd255]};
    }
    cp_resp: coverpoint resp {
      bins okay   = {2'b00};
      bins err    = {2'b01, 2'b10, 2'b11};
    }
    cx_dir_region: cross cp_dir, cp_region;
    cx_dir_burst:  cross cp_dir, cp_burst;
    cx_burst_size: cross cp_burst, cp_size;
  endgroup

  function new(string name = "axi_cov");
    super.new(name);
    cg_axi = new();
  endfunction

  function void sample_item(axi_item tr);
    cg_axi.sample(tr.dir, soc_addr_region(tr.addr), tr.burst, tr.size, tr.len, tr.resp);
  endfunction
endclass
