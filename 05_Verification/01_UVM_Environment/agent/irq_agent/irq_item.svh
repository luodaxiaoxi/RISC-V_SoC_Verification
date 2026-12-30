// ============================================================================
// Interrupt observation item
// ============================================================================
typedef enum int {
  IRQ_TIMER      = 0,
  IRQ_XINTC_VLD  = 1,
  IRQ_PLIC_ME    = 2
} irq_kind_e;

class irq_item extends uvm_sequence_item;
  `uvm_object_utils(irq_item)

  irq_kind_e kind;
  int        index;     // timer index 0..3 for IRQ_TIMER
  bit [39:0] value;     // sampled vector value
  time       sample_time;

  function new(string name = "irq_item");
    super.new(name);
  endfunction

  function string convert2string();
    return $sformatf("IRQ kind=%s index=%0d value=0x%010h",
                     kind.name(), index, value);
  endfunction
endclass
