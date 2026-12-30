// ============================================================================
// SoC scoreboard
//   - checks AXI address legality / response
//   - checks APB accesses target the timer and match reference model read-back
//   - counts interrupts observed on timer_irq / xx_intc_vld / PLIC
//   - verifies expected activity per test configuration
// ============================================================================
`uvm_analysis_imp_decl(_sb_axi)
`uvm_analysis_imp_decl(_sb_apb)
`uvm_analysis_imp_decl(_sb_irq)

class soc_scoreboard extends uvm_scoreboard;
  `uvm_component_utils(soc_scoreboard)

  uvm_analysis_imp_sb_axi #(axi_item, soc_scoreboard) axi_imp;
  uvm_analysis_imp_sb_apb #(apb_item, soc_scoreboard) apb_imp;
  uvm_analysis_imp_sb_irq #(irq_item, soc_scoreboard) irq_imp;

  soc_env_cfg     cfg;
  soc_shared_state state;
  soc_ref_model   ref_model;

  int unsigned axi_cnt;
  int unsigned apb_cnt;
  int unsigned irq_cnt;
  int unsigned apb_timer_reads;
  int unsigned apb_timer_writes;

  function new(string name, uvm_component parent);
    super.new(name, parent);
    axi_imp = new("axi_imp", this);
    apb_imp = new("apb_imp", this);
    irq_imp = new("irq_imp", this);
  endfunction

  // --------------------------------------------------------------------------
  // AXI analysis
  // --------------------------------------------------------------------------
  function void write_sb_axi(axi_item tr);
    soc_region_e region = soc_ref_model::addr_region(tr.addr);
    axi_cnt++;
    if (tr.dir == AXI_READ) state.axi_read_cnt++;
    else                    state.axi_write_cnt++;

    case (region)
      SOC_REGION_ROM:  if (tr.dir == AXI_READ) state.axi_rom_read_cnt++;
      SOC_REGION_SRAM: begin
        if (tr.dir == AXI_READ) begin
          state.axi_sram_read_cnt++;
        end else begin
          state.axi_sram_write_cnt++;
        end
      end
      SOC_REGION_APB:  state.axi_apb_cnt++;
      SOC_REGION_ERR: begin
        state.axi_err_cnt++;
        `uvm_error("SB_AXI", {"Illegal access to error region: ", tr.convert2string()})
      end
      default: begin
        `uvm_error("SB_AXI", {"Unmapped address: ", tr.convert2string()})
      end
    endcase

    if (cfg != null && cfg.check_addr_ranges) begin
      if (tr.resp != 2'b00)
        `uvm_error("SB_AXI", {"Non-OKAY AXI response: ", tr.convert2string()})
      if (tr.burst == 2'b11)
        `uvm_error("SB_AXI", {"Reserved AXI burst type: ", tr.convert2string()})
      if (tr.data.size() != (tr.len + 1))
        `uvm_error("SB_AXI", {"Beat count mismatch: ", tr.convert2string()})
    end
    `uvm_info("SB_AXI", tr.convert2string(), UVM_HIGH)
  endfunction

  // --------------------------------------------------------------------------
  // APB analysis
  // --------------------------------------------------------------------------
  function void write_sb_apb(apb_item tr);
    soc_region_e region = soc_ref_model::addr_region(tr.addr);
    apb_cnt++;
    if (tr.write) state.apb_write_cnt++;
    else          state.apb_read_cnt++;

    if (region != SOC_REGION_APB) begin
      `uvm_error("SB_APB", $sformatf("APB access outside APB region: %s", tr.convert2string()))
      return;
    end

    if (tr.addr >= SOC_TIMER_BASE && tr.addr <= SOC_TIMER_END) begin
      state.apb_timer_ops++;
      if (tr.write) begin
        apb_timer_writes++;
        if (ref_model != null) ref_model.write_apb(tr.addr, tr.data);
      end else begin
        apb_timer_reads++;
        if (cfg != null && cfg.check_timer_readback && ref_model != null) begin
          bit known;
          bit [31:0] exp;
          ref_model.read_apb(tr.addr, known, exp);
          if (known && (tr.data !== exp))
            `uvm_error("SB_APB", $sformatf("Timer read-back mismatch addr=0x%010h got=0x%08h exp=0x%08h",
                                           tr.addr, tr.data, exp))
        end
      end
    end else begin
      `uvm_error("SB_APB", $sformatf("Unexpected APB address: %s", tr.convert2string()))
    end
    `uvm_info("SB_APB", tr.convert2string(), UVM_HIGH)
  endfunction

  // --------------------------------------------------------------------------
  // IRQ analysis
  // --------------------------------------------------------------------------
  function void write_sb_irq(irq_item tr);
    irq_cnt++;
    case (tr.kind)
      IRQ_TIMER: begin
        if (tr.index >= 0 && tr.index < 4) state.timer_irq_cnt[tr.index]++;
        `uvm_info("SB_IRQ", $sformatf("timer_irq[%0d] observed", tr.index), UVM_MEDIUM)
      end
      IRQ_XINTC_VLD: begin
        state.xintc_events++;
        `uvm_info("SB_IRQ", $sformatf("xx_intc_vld=0x%010h observed", tr.value), UVM_HIGH)
      end
      IRQ_PLIC_ME: begin
        state.plic_me_cnt++;
        `uvm_info("SB_IRQ", "PLIC machine external interrupt observed", UVM_MEDIUM)
      end
      default: ;
    endcase
    state.notify_irq();
  endfunction

  // --------------------------------------------------------------------------
  // End-of-test checks
  // --------------------------------------------------------------------------
  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (cfg == null) begin
      `uvm_error("SB_CFG", "cfg is null")
      return;
    end

    if (cfg.expect_axi_activity && (state.axi_read_cnt + state.axi_write_cnt == 0))
      `uvm_error("SB_CHK", "Expected AXI activity but no AXI transaction was observed")

    // Note: C910 L1/L2 are write-back, so firmware stores may stay in cache;
    // AXI SRAM activity is usually dominated by cache-line fills (reads).
    if (cfg.expect_sram_access &&
        (state.axi_sram_read_cnt + state.axi_sram_write_cnt == 0))
      `uvm_error("SB_CHK", $sformatf("Expected SRAM access, got rd=%0d wr=%0d",
                 state.axi_sram_read_cnt, state.axi_sram_write_cnt))

    if (cfg.expect_apb_activity && apb_cnt == 0)
      `uvm_error("SB_CHK", "Expected APB activity but no APB transaction was observed")

    if (cfg.expect_timer_ops && state.apb_timer_ops == 0)
      `uvm_error("SB_CHK", "Expected timer register accesses but none observed")

    if (cfg.expect_timer_irq) begin
      if (state.timer_irq_cnt[0] == 0)
        `uvm_error("SB_CHK", "Expected timer_irq[0] pulse but none observed")
      if (state.xintc_events == 0)
        `uvm_error("SB_CHK", "Expected xx_intc_vld activity but none observed")
    end

    if (cfg.expect_plic_irq && state.plic_me_cnt == 0)
      `uvm_error("SB_CHK", "Expected PLIC machine external interrupt but none observed")

    if (!state.fw_pass)
      `uvm_error("SB_CHK", "Firmware test did not report PASS")

    `uvm_info("SB_SUMMARY", $sformatf(
      "\n  AXI: rd=%0d wr=%0d (rom_rd=%0d sram_rd=%0d sram_wr=%0d apb=%0d err=%0d)\n  APB: rd=%0d wr=%0d timer_ops=%0d (timer_rd=%0d timer_wr=%0d)\n  IRQ: timer0=%0d xintc=%0d plic_me=%0d\n  FW : done=%0b pass=%0b",
      state.axi_read_cnt, state.axi_write_cnt, state.axi_rom_read_cnt,
      state.axi_sram_read_cnt, state.axi_sram_write_cnt, state.axi_apb_cnt, state.axi_err_cnt,
      state.apb_read_cnt, state.apb_write_cnt, state.apb_timer_ops,
      apb_timer_reads, apb_timer_writes,
      state.timer_irq_cnt[0], state.xintc_events, state.plic_me_cnt,
      state.fw_done, state.fw_pass), UVM_LOW)
  endfunction
endclass
