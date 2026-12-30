// ============================================================================
// RAL adapter: APB item <-> uvm_reg_bus_op
// The APB monitor is passive, so this adapter is used together with
// uvm_reg_predictor to keep the RAL mirror updated from observed bus traffic.
// ============================================================================
class apb_reg_adapter extends uvm_reg_adapter;
  `uvm_object_utils(apb_reg_adapter)

  function new(string name = "apb_reg_adapter");
    super.new(name);
    supports_byte_enable = 1'b0;
    provides_responses   = 1'b0;
  endfunction

  virtual function uvm_sequence_item reg2bus(const ref uvm_reg_bus_op rw);
    apb_item tr = apb_item::type_id::create("apb_reg_tr");
    tr.addr  = rw.addr[39:0];
    tr.write = (rw.kind == UVM_WRITE);
    tr.data  = rw.data[31:0];
    return tr;
  endfunction

  virtual function void bus2reg(uvm_sequence_item bus_item, ref uvm_reg_bus_op rw);
    apb_item tr;
    if (!$cast(tr, bus_item)) begin
      `uvm_fatal("APB_ADAPTER", "bus_item is not an apb_item")
      return;
    end
    rw.kind   = tr.write ? UVM_WRITE : UVM_READ;
    rw.addr   = tr.addr;
    rw.data   = tr.data;
    rw.status = UVM_IS_OK;
  endfunction
endclass
