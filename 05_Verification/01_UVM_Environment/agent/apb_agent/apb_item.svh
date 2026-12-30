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

  function new(string name = "apb_item");
    super.new(name);
  endfunction

  function string convert2string();
    return $sformatf("APB_%s addr=0x%010h data=0x%08h resp=%0d",
                     write ? "WR" : "RD", addr, data, resp);
  endfunction
endclass
