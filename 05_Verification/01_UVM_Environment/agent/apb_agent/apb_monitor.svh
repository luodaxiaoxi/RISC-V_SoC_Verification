// ============================================================================
// APB monitor - passive (APB bridge master -> timer slave, PS2 window)
// ============================================================================
class apb_monitor extends uvm_monitor;
  `uvm_component_utils(apb_monitor)

  virtual apb_if vif;
  uvm_analysis_port #(apb_item) ap;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual apb_if)::get(this, "", "apb_vif", vif))
      `uvm_fatal("APB_MON", "virtual interface apb_vif not found in config_db")
  endfunction

  task run_phase(uvm_phase phase);
    bit      have_setup = 1'b0;
    bit      prev_access = 1'b0;
    apb_item cur;

    forever begin
      @(vif.mon_cb);
      if (!vif.rst_n) begin
        have_setup  = 1'b0;
        prev_access = 1'b0;
        continue;
      end

      // SETUP phase: psel=1, penable=0
      if (vif.mon_cb.psel && !vif.mon_cb.penable) begin
        cur = apb_item::type_id::create("apb_tr");
        cur.addr       = vif.mon_cb.paddr;
        cur.write      = vif.mon_cb.pwrite;
        cur.start_time = $time;
        if (cur.write)
          cur.data = vif.mon_cb.pwdata;
        have_setup = 1'b1;
      end

      // ACCESS phase: psel=1, penable=1 (emit on first access cycle)
      if (vif.mon_cb.psel && vif.mon_cb.penable && !prev_access) begin
        if (!have_setup) begin
          `uvm_warning("APB_MON", "APB access phase without SETUP phase observed")
        end else begin
          if (!cur.write)
            cur.data = vif.mon_cb.prdata;
          cur.end_time = $time;
          cur.resp     = 2'b00;
          ap.write(cur);
          `uvm_info("APB_MON", {"DONE ", cur.convert2string()}, UVM_HIGH)
          have_setup = 1'b0;
        end
      end

      prev_access = vif.mon_cb.psel && vif.mon_cb.penable;
    end
  endtask
endclass
