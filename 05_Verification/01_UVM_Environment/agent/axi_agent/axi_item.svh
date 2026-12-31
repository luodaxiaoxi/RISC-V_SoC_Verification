// ============================================================================
// AXI transaction item
//   - preserves per-beat data/strb/resp/last arrays and synthetic WID
//   - carries timing, reset epoch and complete/cancel state
// ============================================================================
typedef enum bit {AXI_READ = 1'b0, AXI_WRITE = 1'b1} axi_dir_e;

class axi_item extends uvm_sequence_item;
  `uvm_object_utils(axi_item)

  axi_dir_e      dir;
  bit [39:0]     addr;
  bit [7:0]      id;
  bit [7:0]      len;
  bit [2:0]      size;
  bit [1:0]      burst;
  bit [2:0]      prot;
  bit [3:0]      cache;
  bit            lock;
  bit [127:0]    data[$];
  bit [15:0]     strb[$];
  bit [1:0]      resp_q[$];   // read: per-beat RRESP; write: single BRESP on completion
  bit            last_q[$];   // per-beat RLAST (read) / WLAST (write)
  bit [7:0]      wid_q[$];    // per-W-beat synthetic WID
  bit [1:0]      resp;        // response summary (last observed / B response)
  time           start_time;
  time           end_time;
  int unsigned   aw_to_w_delay_cycles; // active driver decoupling delay (IP bench)
  // Observation metadata for coverage/checkers (EV-11)
  int unsigned   outstanding_rd;       // pending reads before AR accept
  int unsigned   outstanding_wr;       // pending writes before AW accept
  bit            cross_id_order;       // response completed out of request order
  bit            w_before_aw;          // W beat observed before AW accept
  int unsigned   aw_w_gap_cycles;      // AW accept to first W beat (cycles)
  int unsigned   stall_cycles;         // VALID&&!READY stalled cycles for txn
  int unsigned   accept_order;         // monitor accept sequence number
  longint unsigned aw_accept_cycle;    // monitor internal AW accept cycle
  int unsigned   epoch;       // TB reset epoch label (no interface epoch bit)
  bit            complete;    // transaction completed normally
  bit            canceled;    // transaction canceled by reset/abort

  function new(string name = "axi_item");
    super.new(name);
    start_time = 0;
    end_time   = 0;
    aw_to_w_delay_cycles = 0;
    outstanding_rd = 0;
    outstanding_wr = 0;
    cross_id_order = 1'b0;
    w_before_aw = 1'b0;
    aw_w_gap_cycles = 0;
    stall_cycles = 0;
    accept_order = 0;
    aw_accept_cycle = 0;
    epoch    = 0;
    complete = 1'b0;
    canceled = 1'b0;
  endfunction

  function int unsigned beat_count();
    return len + 1;
  endfunction

  virtual function void do_copy(uvm_object rhs);
    axi_item rhs_;
    super.do_copy(rhs);
    if (!$cast(rhs_, rhs))
      `uvm_fatal("AXI_ITEM", "do_copy: rhs is not axi_item")
    dir        = rhs_.dir;
    addr       = rhs_.addr;
    id         = rhs_.id;
    len        = rhs_.len;
    size       = rhs_.size;
    burst      = rhs_.burst;
    prot       = rhs_.prot;
    cache      = rhs_.cache;
    lock       = rhs_.lock;
    data       = rhs_.data;
    strb       = rhs_.strb;
    resp_q     = rhs_.resp_q;
    last_q     = rhs_.last_q;
    wid_q      = rhs_.wid_q;
    resp       = rhs_.resp;
    start_time = rhs_.start_time;
    end_time   = rhs_.end_time;
    aw_to_w_delay_cycles = rhs_.aw_to_w_delay_cycles;
    outstanding_rd = rhs_.outstanding_rd;
    outstanding_wr = rhs_.outstanding_wr;
    cross_id_order = rhs_.cross_id_order;
    w_before_aw = rhs_.w_before_aw;
    aw_w_gap_cycles = rhs_.aw_w_gap_cycles;
    stall_cycles = rhs_.stall_cycles;
    accept_order = rhs_.accept_order;
    aw_accept_cycle = rhs_.aw_accept_cycle;
    epoch      = rhs_.epoch;
    complete   = rhs_.complete;
    canceled   = rhs_.canceled;
  endfunction

  virtual function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    axi_item rhs_;
    bit eq;
    eq = super.do_compare(rhs, comparer);
    if (!$cast(rhs_, rhs)) return 1'b0;
    eq &= (dir == rhs_.dir) && (addr == rhs_.addr) && (id == rhs_.id) &&
          (len == rhs_.len) && (size == rhs_.size) && (burst == rhs_.burst) &&
          (prot == rhs_.prot) && (cache == rhs_.cache) && (lock == rhs_.lock) &&
          (resp == rhs_.resp) && (start_time == rhs_.start_time) &&
          (end_time == rhs_.end_time) &&
          (aw_to_w_delay_cycles == rhs_.aw_to_w_delay_cycles) &&
          (outstanding_rd == rhs_.outstanding_rd) &&
          (outstanding_wr == rhs_.outstanding_wr) &&
          (cross_id_order == rhs_.cross_id_order) &&
          (w_before_aw == rhs_.w_before_aw) &&
          (aw_w_gap_cycles == rhs_.aw_w_gap_cycles) &&
          (stall_cycles == rhs_.stall_cycles) &&
          (accept_order == rhs_.accept_order) &&
          (aw_accept_cycle == rhs_.aw_accept_cycle) &&
          (epoch == rhs_.epoch) &&
          (complete == rhs_.complete) && (canceled == rhs_.canceled);
    if (data.size() != rhs_.data.size()) eq = 1'b0;
    else foreach (data[i]) eq &= (data[i] == rhs_.data[i]);
    if (strb.size() != rhs_.strb.size()) eq = 1'b0;
    else foreach (strb[i]) eq &= (strb[i] == rhs_.strb[i]);
    if (resp_q.size() != rhs_.resp_q.size()) eq = 1'b0;
    else foreach (resp_q[i]) eq &= (resp_q[i] == rhs_.resp_q[i]);
    if (last_q.size() != rhs_.last_q.size()) eq = 1'b0;
    else foreach (last_q[i]) eq &= (last_q[i] == rhs_.last_q[i]);
    if (wid_q.size() != rhs_.wid_q.size()) eq = 1'b0;
    else foreach (wid_q[i]) eq &= (wid_q[i] == rhs_.wid_q[i]);
    return eq;
  endfunction

  function string convert2string();
    string s;
    s = $sformatf({"%s addr=0x%010h id=%0d len=%0d size=%0d burst=%0d resp=%0d ",
                   "beats=%0d outstanding=%0d/%0d cross_order=%0b w_before_aw=%0b ",
                   "aw_w_gap=%0d stall=%0d epoch=%0d complete=%0b canceled=%0b"},
                  (dir == AXI_READ) ? "AXI_RD" : "AXI_WR",
                  addr, id, len, size, burst, resp, data.size(),
                  outstanding_rd, outstanding_wr, cross_id_order,
                  w_before_aw, aw_w_gap_cycles, stall_cycles, epoch,
                  complete, canceled);
    return s;
  endfunction
endclass
