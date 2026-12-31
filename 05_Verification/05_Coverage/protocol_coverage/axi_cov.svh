// ============================================================================
// AXI protocol functional coverage (EV-11)
//   - response class separated: OKAY / EXOKAY / SLVERR / DECERR
//     (EXOKAY is a legal response class, not an error)
//   - outstanding count, cross-ID ordering, AW/W order and gap, stall cycles,
//     lane offset / WSTRB class, 4KB boundary and traffic-in-flight reset
//     (reset coverage is sampled separately by cg_reset in soc_func_cov)
// ============================================================================
class axi_cov extends uvm_object;
  `uvm_object_utils(axi_cov)

  covergroup cg_axi with function sample(
      axi_dir_e dir, soc_region_e region, bit [1:0] burst, bit [2:0] size,
      bit [7:0] len, bit [1:0] resp, bit [15:0] wstrb, bit [3:0] lane_off,
      int unsigned outstanding, bit cross_id_order, bit w_before_aw,
      int unsigned aw_w_gap, int unsigned stall_cycles,
      bit at_page_start, bit at_page_end, bit crosses_4k);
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
      bins single     = {8'd0};
      bins len_1_3    = {[8'd1:8'd3]};
      bins len_4_15   = {[8'd4:8'd15]};
      bins len_16_255 = {[8'd16:8'd255]};
    }
    cp_resp: coverpoint resp {
      bins okay   = {2'b00};
      bins exokay = {2'b01};
      bins slverr = {2'b10};
      bins decerr = {2'b11};
    }
    cp_outstanding: coverpoint outstanding {
      bins none      = {0};
      bins one       = {1};
      bins two_three = {[2:3]};
      bins four_plus = {[4:$]};
    }
    cp_cross_order: coverpoint cross_id_order {
      bins in_order     = {0};
      bins out_of_order = {1};
    }
    cp_aw_w_order: coverpoint w_before_aw iff (dir == AXI_WRITE) {
      bins aw_before_w = {0};
      bins w_before_aw = {1};
    }
    cp_aw_w_gap: coverpoint aw_w_gap iff (dir == AXI_WRITE && !w_before_aw) {
      bins zero  = {0};
      bins short_1_3 = {[1:3]};
      bins long_4plus = {[4:$]};
    }
    cp_stall: coverpoint stall_cycles {
      bins none = {0};
      bins short_1_3 = {[1:3]};
      bins long_4plus = {[4:$]};
    }
    cp_wr_lane: coverpoint lane_off iff (dir == AXI_WRITE) {
      bins lane0 = {0};
      bins lane1 = {4};
      bins lane2 = {8};
      bins lane3 = {12};
      bins other = {[1:3], [5:7], [9:11], [13:15]};
    }
    cp_wstrb: coverpoint wstrb iff (dir == AXI_WRITE) {
      bins full    = {16'hffff};
      bins partial = {[16'h0001:16'hfffe]};
      bins zero    = {16'h0000};
    }
    cx_wr_lane_strobe: cross cp_wr_lane, cp_wstrb;
    cp_boundary: coverpoint {at_page_start, at_page_end, crosses_4k} {
      bins page_start  = {3'b100};
      bins page_end    = {3'b010};
      bins crossing_4k = {3'b001, 3'b011, 3'b101, 3'b111};
      bins other       = {3'b000};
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
    soc_region_e region;
    int unsigned nbeats;
    bit [15:0] wstrb;
    int unsigned outstanding;
    int unsigned total_bytes;
    int unsigned start_off;
    bit at_start, at_end, cross4k;
    region = soc_addr_region(tr.addr);
    nbeats = (tr.data.size() > 0) ? tr.data.size() : 1;
    wstrb = (tr.dir == AXI_WRITE && tr.strb.size() > 0) ? tr.strb[0] : 16'h0;
    outstanding = (tr.dir == AXI_READ) ? tr.outstanding_rd : tr.outstanding_wr;
    total_bytes = (int'(tr.len) + 1) << tr.size;
    start_off = tr.addr[11:0];
    at_start = (start_off == 0);
    at_end = ((start_off + total_bytes) == 4096);
    cross4k = ((start_off + total_bytes) > 4096);
    if (tr.resp_q.size() > 0) begin
      for (int unsigned b = 0; b < tr.resp_q.size(); b++) begin
        cg_axi.sample(tr.dir, region, tr.burst, tr.size, tr.len,
                      tr.resp_q[b], wstrb, tr.addr[3:0], outstanding,
                      tr.cross_id_order, tr.w_before_aw, tr.aw_w_gap_cycles,
                      tr.stall_cycles, at_start, at_end, cross4k);
      end
    end else begin
      cg_axi.sample(tr.dir, region, tr.burst, tr.size, tr.len, tr.resp,
                    wstrb, tr.addr[3:0], outstanding, tr.cross_id_order,
                    tr.w_before_aw, tr.aw_w_gap_cycles, tr.stall_cycles,
                    at_start, at_end, cross4k);
    end
  endfunction
endclass
