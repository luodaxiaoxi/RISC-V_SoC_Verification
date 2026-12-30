// ============================================================================
// Cross coverage between bus type / direction / address region
// ============================================================================
class cross_cov extends uvm_object;
  `uvm_object_utils(cross_cov)

  typedef enum int {BUS_AXI = 0, BUS_APB = 1} bus_e;

  covergroup cg_bus with function sample(bus_e bus, bit is_write, soc_region_e region);
    option.per_instance = 1;
    cp_bus: coverpoint bus {
      bins axi = {BUS_AXI};
      bins apb = {BUS_APB};
    }
    cp_write: coverpoint is_write {
      bins rd = {1'b0};
      bins wr = {1'b1};
    }
    cp_region: coverpoint region {
      bins rom  = {SOC_REGION_ROM};
      bins sram = {SOC_REGION_SRAM};
      bins apb  = {SOC_REGION_APB};
      bins err  = {SOC_REGION_ERR};
    }
    cx_bus_region: cross cp_bus, cp_region {
      ignore_bins apb_non_apb = binsof(cp_bus.apb) && !binsof(cp_region.apb);
    }
    cx_bus_dir: cross cp_bus, cp_write;
  endgroup

  function new(string name = "cross_cov");
    super.new(name);
    cg_bus = new();
  endfunction

  function void sample_axi(axi_item tr);
    cg_bus.sample(BUS_AXI, (tr.dir == AXI_WRITE), soc_addr_region(tr.addr));
  endfunction

  function void sample_apb(apb_item tr);
    cg_bus.sample(BUS_APB, tr.write, soc_addr_region(tr.addr));
  endfunction
endclass
