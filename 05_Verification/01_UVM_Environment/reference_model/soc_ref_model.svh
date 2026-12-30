// ============================================================================
// Reference model (SV + DPI-C)
//   - DPI-C helper functions: address region decode, PLIC irq id mapping
//   - Timer register shadow used to check APB read-back of load/ctrl regs
// ============================================================================

// DPI-C imports (implemented in reference_model/dpi/soc_dpi_model.c)
import "DPI-C" function int dpi_soc_addr_region(input longint unsigned addr);
import "DPI-C" function int dpi_soc_plic_irq_id(input int timer_idx);

class soc_ref_model extends uvm_object;
  `uvm_object_utils(soc_ref_model)

  bit [31:0] timer_load [4];
  bit [31:0] timer_ctrl [4];
  bit        timer_has_load_seen [4];
  bit        timer_has_ctrl_seen [4];

  function new(string name = "soc_ref_model");
    super.new(name);
    reset();
  endfunction

  function void reset();
    for (int i = 0; i < 4; i++) begin
      timer_load[i] = '0;
      timer_ctrl[i] = '0;
      timer_has_load_seen[i] = 1'b0;
      timer_has_ctrl_seen[i] = 1'b0;
    end
  endfunction

  // DPI-C based region decode
  static function soc_region_e addr_region(bit [39:0] addr);
    int r = dpi_soc_addr_region(addr);
    case (r)
      0: return SOC_REGION_ROM;
      1: return SOC_REGION_SRAM;
      2: return SOC_REGION_APB;
      3: return SOC_REGION_ERR;
      default: return SOC_REGION_OTHER;
    endcase
  endfunction

  // DPI-C based PLIC source ID mapping for timer irq index 0..3
  static function int timer_plic_id(int idx);
    return dpi_soc_plic_irq_id(idx);
  endfunction

  // Timer channel decode from APB address: returns 0..3 or -1
  static function int timer_channel(bit [39:0] addr);
    bit [39:0] off;
    if (addr < SOC_TIMER_BASE || addr > SOC_TIMER_END) return -1;
    off = addr - SOC_TIMER_BASE;
    if (off < 40'h50) return off / 40'h14;
    return -1;
  endfunction

  // Update shadow on observed APB write
  function void write_apb(bit [39:0] addr, bit [31:0] data);
    bit [39:0] off;
    int ch;
    if (addr < SOC_TIMER_BASE || addr > SOC_TIMER_END) return;
    off = addr - SOC_TIMER_BASE;
    if (off >= 40'h50) return;
    ch = off / 40'h14;
    off = off % 40'h14;
    if (ch < 0 || ch > 3) return;
    case (off)
      40'h00: begin timer_load[ch] = data; timer_has_load_seen[ch] = 1'b1; end
      40'h08: begin timer_ctrl[ch] = data & 32'h7; timer_has_ctrl_seen[ch] = 1'b1; end
      default: ;
    endcase
  endfunction

  // Predict APB read data when deterministic; known=0 for dynamic regs
  function void read_apb(bit [39:0] addr, output bit known, output bit [31:0] exp);
    bit [39:0] off;
    int ch;
    known = 1'b0;
    exp   = 32'h0;
    if (addr < SOC_TIMER_BASE || addr > SOC_TIMER_END) return;
    off = addr - SOC_TIMER_BASE;
    if (off >= 40'h50) return;
    ch = off / 40'h14;
    off = off % 40'h14;
    if (ch < 0 || ch > 3) return;
    if (off == 40'h00) begin
      known = 1'b1;
      exp   = timer_load[ch];
    end else if (off == 40'h08) begin
      known = 1'b1;
      exp   = timer_ctrl[ch];
    end
  endfunction
endclass
