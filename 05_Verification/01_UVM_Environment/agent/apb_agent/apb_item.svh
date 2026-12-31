// ============================================================================
// APB transaction item
// ============================================================================
class apb_item extends uvm_sequence_item;
  `uvm_object_utils(apb_item)

  bit [39:0] addr;
  bit        write;
  bit [31:0] data;
  bit [1:0]  resp;
  time       start_time;
  time       end_time;
  int unsigned epoch;
  bit        complete;
  bit        canceled;

  function new(string name = "apb_item");
    super.new(name);
    start_time = 0;
    end_time   = 0;
    epoch    = 0;
    complete = 1'b0;
    canceled = 1'b0;
  endfunction

  virtual function void do_copy(uvm_object rhs);
    apb_item rhs_;
    super.do_copy(rhs);
    if (!$cast(rhs_, rhs))
      `uvm_fatal("APB_ITEM", "do_copy: rhs is not apb_item")
    addr       = rhs_.addr;
    write      = rhs_.write;
    data       = rhs_.data;
    resp       = rhs_.resp;
    start_time = rhs_.start_time;
    end_time   = rhs_.end_time;
    epoch      = rhs_.epoch;
    complete   = rhs_.complete;
    canceled   = rhs_.canceled;
  endfunction

  virtual function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    apb_item rhs_;
    bit eq;
    eq = super.do_compare(rhs, comparer);
    if (!$cast(rhs_, rhs)) return 1'b0;
    eq &= (addr == rhs_.addr) && (write == rhs_.write) &&
          (data == rhs_.data) && (resp == rhs_.resp) &&
          (start_time == rhs_.start_time) && (end_time == rhs_.end_time) &&
          (epoch == rhs_.epoch) && (complete == rhs_.complete) &&
          (canceled == rhs_.canceled);
    return eq;
  endfunction

  function string convert2string();
    return $sformatf("APB_%s addr=0x%010h data=0x%08h resp=%0d epoch=%0d complete=%0b canceled=%0b",
                     write ? "WR" : "RD", addr, data, resp, epoch,
                     complete, canceled);
  endfunction
endclass
