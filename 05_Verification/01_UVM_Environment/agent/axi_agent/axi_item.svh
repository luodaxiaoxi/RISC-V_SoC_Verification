// ============================================================================
// AXI transaction item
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
  bit [1:0]      resp;
  time           start_time;
  time           end_time;

  function new(string name = "axi_item");
    super.new(name);
  endfunction

  function int unsigned beat_count();
    return len + 1;
  endfunction

  function string convert2string();
    string s;
    s = $sformatf("%s addr=0x%010h id=%0d len=%0d size=%0d burst=%0d resp=%0d beats=%0d",
                  (dir == AXI_READ) ? "AXI_RD" : "AXI_WR",
                  addr, id, len, size, burst, resp, data.size());
    return s;
  endfunction
endclass
