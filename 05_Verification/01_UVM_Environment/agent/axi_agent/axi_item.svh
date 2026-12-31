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
  int unsigned   epoch;       // TB reset epoch label (no interface epoch bit)
  bit            complete;    // transaction completed normally
  bit            canceled;    // transaction canceled by reset/abort

  function new(string name = "axi_item");
    super.new(name);
    start_time = 0;
    end_time   = 0;
    aw_to_w_delay_cycles = 0;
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
    s = $sformatf("%s addr=0x%010h id=%0d len=%0d size=%0d burst=%0d resp=%0d beats=%0d epoch=%0d complete=%0b canceled=%0b",
                  (dir == AXI_READ) ? "AXI_RD" : "AXI_WR",
                  addr, id, len, size, burst, resp, data.size(), epoch,
                  complete, canceled);
    return s;
  endfunction
endclass
