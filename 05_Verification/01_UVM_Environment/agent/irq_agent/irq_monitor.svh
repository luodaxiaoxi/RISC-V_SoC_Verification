// ============================================================================
// Interrupt monitor - observes timer irq vector, xx_intc_vld and PLIC me_int
// ============================================================================
class irq_monitor extends uvm_monitor;
  `uvm_component_utils(irq_monitor)

  virtual irq_if vif;
  uvm_analysis_port #(irq_item) ap;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual irq_if)::get(this, "", "irq_vif", vif))
      `uvm_fatal("IRQ_MON", "virtual interface irq_vif not found in config_db")
  endfunction

  task run_phase(uvm_phase phase);
    bit [3:0]  prev_timer = '0;
    bit [39:0] prev_xintc = '0;
    bit        prev_me    = 1'b0;

    forever begin
      @(vif.mon_cb);
      if (!vif.rst_n) begin
        prev_timer = '0;
        prev_xintc = '0;
        prev_me    = 1'b0;
        continue;
      end

      // rising edge per timer irq line
      for (int i = 0; i < 4; i++) begin
        if (vif.mon_cb.timer_irq[i] && !prev_timer[i]) begin
          irq_item tr = irq_item::type_id::create("timer_irq_tr");
          tr.kind        = IRQ_TIMER;
          tr.index       = i;
          tr.value       = {36'b0, vif.mon_cb.timer_irq};
          tr.sample_time = $time;
          ap.write(tr);
          `uvm_info("IRQ_MON", $sformatf("timer_irq[%0d] rising", i), UVM_HIGH)
        end
      end

      // external interrupt vector changes (rising bits)
      if ((vif.mon_cb.xx_intc_vld & ~prev_xintc) != '0) begin
        irq_item tr = irq_item::type_id::create("xintc_tr");
        tr.kind        = IRQ_XINTC_VLD;
        tr.index       = 0;
        tr.value       = vif.mon_cb.xx_intc_vld;
        tr.sample_time = $time;
        ap.write(tr);
      end

      // C910 PLIC machine external interrupt
      if (vif.mon_cb.plic_core0_me_int && !prev_me) begin
        irq_item tr = irq_item::type_id::create("plic_me_tr");
        tr.kind        = IRQ_PLIC_ME;
        tr.index       = 0;
        tr.value       = 40'b0;
        tr.sample_time = $time;
        ap.write(tr);
      end

      prev_timer = vif.mon_cb.timer_irq;
      prev_xintc = vif.mon_cb.xx_intc_vld;
      prev_me    = vif.mon_cb.plic_core0_me_int;
    end
  endtask
endclass
