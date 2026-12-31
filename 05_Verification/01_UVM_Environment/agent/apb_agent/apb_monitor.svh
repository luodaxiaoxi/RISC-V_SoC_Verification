// ============================================================================
// APB monitor - passive (APB bridge master -> timer slot, PS2)
//   - fixed two-cycle SETUP (PSEL=1,PENABLE=0) -> ACCESS (PSEL=1,PENABLE=1)
//   - shared PENABLE with PSEL=0 belongs to other slots and is ignored
//   - checks missing SETUP, sustained ACCESS, payload change, X/Z payloads
// ============================================================================
class apb_monitor extends uvm_monitor;
  `uvm_component_utils(apb_monitor)

  apb_agent_cfg cfg;
  virtual apb_if vif;
  uvm_analysis_port #(apb_item) ap;

  apb_item cur;
  bit      have_setup;
  bit      prev_access;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    ap = new("ap", this);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(apb_agent_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("APB_MON", "apb_agent_cfg 'cfg' not found in config_db")
    if (cfg == null || cfg.vif == null)
      `uvm_fatal("APB_MON", "apb_agent_cfg.vif is null")
    vif = cfg.vif;
  endfunction

  function void abort_setup(string why);
    if (have_setup && cur != null) begin
      cur.canceled = 1'b1;
      cur.complete = 1'b0;
      cur.end_time = $time;
      if (cfg.state != null && cfg.state.pending_apb_txns > 0)
        cfg.state.pending_apb_txns--;
    end
    `uvm_error("APB_MON_SETUP", why)
    have_setup = 1'b0;
  endfunction

  task run_phase(uvm_phase phase);
    have_setup  = 1'b0;
    prev_access = 1'b0;
    forever begin
      bit psel;
      bit penable;
      @(vif.mon_cb);
      if (!vif.rst_n) begin
        if (have_setup && cur != null) begin
          cur.canceled = 1'b1;
          cur.complete = 1'b0;
          cur.end_time = $time;
        end
        have_setup  = 1'b0;
        prev_access = 1'b0;
        if (cfg.state != null) cfg.state.pending_apb_txns = 0;
        continue;
      end

      psel    = vif.mon_cb.psel;
      penable = vif.mon_cb.penable;

      if (psel && !penable) begin
        // SETUP phase for timer slot
        if (have_setup)
          abort_setup("New APB SETUP before previous ACCESS completed");
        if ($isunknown({vif.mon_cb.pwrite, vif.mon_cb.paddr}) ||
            (vif.mon_cb.pwrite && $isunknown(vif.mon_cb.pwdata))) begin
          `uvm_error("APB_MON_XZ", "APB SETUP payload contains X/Z")
          have_setup = 1'b0;
        end else begin
          cur = apb_item::type_id::create("apb_tr");
          cur.addr       = vif.mon_cb.paddr;
          cur.write      = vif.mon_cb.pwrite;
          cur.start_time = $time;
          cur.epoch      = (cfg.state != null) ? cfg.state.epoch : 0;
          if (cur.write)
            cur.data = vif.mon_cb.pwdata;
          have_setup = 1'b1;
          if (cfg.state != null) cfg.state.pending_apb_txns++;
        end
      end else if (psel && penable) begin
        // ACCESS phase
        if (have_setup && cur != null) begin
          if (vif.mon_cb.paddr !== cur.addr ||
              vif.mon_cb.pwrite !== cur.write ||
              (cur.write && vif.mon_cb.pwdata !== cur.data))
            `uvm_error("APB_MON_PAYLOAD",
              "APB payload changed between SETUP and ACCESS")
          if (!cur.write) begin
            if ($isunknown(vif.mon_cb.prdata))
              `uvm_error("APB_MON_XZ", "APB PRDATA contains X/Z during read ACCESS")
            cur.data = vif.mon_cb.prdata;
          end
          cur.end_time = $time;
          cur.resp     = 2'b00;
          cur.complete = 1'b1;
          if (cfg.state != null && cfg.state.pending_apb_txns > 0)
            cfg.state.pending_apb_txns--;
          ap.write(cur);
          `uvm_info("APB_MON", {"DONE ", cur.convert2string()}, UVM_HIGH)
          have_setup = 1'b0;
        end else if (prev_access) begin
          `uvm_error("APB_MON_ACCESS",
            "APB ACCESS phase held more than one cycle without new SETUP")
        end else begin
          `uvm_error("APB_MON_SETUP", "APB ACCESS phase without SETUP phase")
        end
      end else if (!psel) begin
        // Other slot or idle. Shared PENABLE with PSEL=0 is not our slot and
        // must not be reported as a timer-slot protocol error.
        if (have_setup)
          abort_setup("APB SETUP aborted: PSEL dropped before ACCESS phase");
      end

      prev_access = psel && penable;
    end
  endtask

  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (have_setup)
      `uvm_error("APB_MON_PENDING", "Incomplete APB SETUP at check_phase")
  endfunction
endclass
