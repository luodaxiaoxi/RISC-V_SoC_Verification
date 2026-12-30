// ============================================================================
// DMA transfer sequence TEMPLATE
// The minimal SoC has no DMA engine (04_RTL/dma is reserved). This sequence
// documents the intended structure once an AXI DMA master is added.
// ============================================================================
class dma_transfer_seq extends uvm_sequence #(uvm_sequence_item);
  `uvm_object_utils(dma_transfer_seq)

  bit [39:0] src_addr = 40'h0008_0000;
  bit [39:0] dst_addr = 40'h0009_0000;
  int unsigned length_bytes = 32;

  function new(string name = "dma_transfer_seq");
    super.new(name);
  endfunction

  virtual task body();
    `uvm_info("DMA_SEQ", $sformatf("DMA not present in minimal SoC (src=0x%0h dst=0x%0h len=%0d) - placeholder",
              src_addr, dst_addr, length_bytes), UVM_LOW)
  endtask
endclass
