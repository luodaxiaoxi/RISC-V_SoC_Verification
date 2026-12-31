// ============================================================================
// Cycle-oriented Timer oracle (EV-08)
// Models 04_RTL/peripheral/timer.v semantics:
//   - 4 channels, stride 0x14, LOAD/CURRENT/CTRL/CLEAR/STATUS
//   - global TIMER_INT (0xa0), CLEAR_ALL (0xa4), RAW_STATUS (0xa8)
//   - counter: reload on enable rising edge or when counter==0;
//     mode=1 loads LOAD_COUNT, mode=0 loads 0xffffffff; decrements when enabled
//   - interrupt_reg captures (counter==0), raw_int is set one cycle later
//     while enabled; event has priority over clear; clear only when disabled
//     or enabled with no event; disabling clears raw_int
//   - APB write updates LOAD/CTRL registers at the edge, after the timer logic
//     sampled the old register values; CLEAR read has side effect (returns 0).
//
// Usage contract for deterministic stepping:
//   - call apb_write()/apb_read() to queue/observe an APB transfer that is
//     sampled on the next rising edge
//   - call tick() once per rising edge (or reset() on reset)
//   - reads return the register value visible before that edge
// ============================================================================
class soc_timer_oracle extends uvm_object;
  `uvm_object_utils(soc_timer_oracle)

  bit [31:0] load_count[4];
  bit [2:0]  control[4];
  bit [31:0] counter[4];
  bit        interrupt_reg[4];
  bit        raw_int[4];
  bit        enable_flop[4];

  bit        pending_clear[4];
  bit        pending_load_wr[4];
  bit [31:0] pending_load_data[4];
  bit        pending_ctrl_wr[4];
  bit [2:0]  pending_ctrl_data[4];

  function new(string name = "soc_timer_oracle");
    super.new(name);
    reset();
  endfunction

  function void reset();
    for (int ch = 0; ch < 4; ch++) begin
      load_count[ch]         = 32'h0;
      control[ch]            = 3'b0;
      counter[ch]            = 32'hffff_ffff;
      interrupt_reg[ch]      = 1'b0;
      raw_int[ch]            = 1'b0;
      enable_flop[ch]        = 1'b0;
      pending_clear[ch]      = 1'b0;
      pending_load_wr[ch]    = 1'b0;
      pending_load_data[ch]  = 32'h0;
      pending_ctrl_wr[ch]    = 1'b0;
      pending_ctrl_data[ch]  = 3'b0;
    end
  endfunction

  // Decode full address into channel (-1 global/reserved) and word offset.
  static function bit decode(bit [39:0] addr, output int ch, output int word);
    bit [39:0] off;
    int w;
    ch = -1;
    word = -1;
    if (addr < SOC_TIMER_BASE || addr > SOC_TIMER_END) return 1'b0;
    off = addr - SOC_TIMER_BASE;
    w = int'(off >> 2);
    word = w;
    if (w >= 0 && w < 20) ch = w / 5;
    return 1'b1;
  endfunction

  function bit [31:0] read_reg_now(bit [39:0] addr);
    int ch, word, local_off;
    bit [3:0] t_int;
    if (!decode(addr, ch, word)) return 32'h0;
    if (ch >= 0) begin
      local_off = word % 5;
      case (local_off)
        0: return load_count[ch];
        1: return counter[ch];
        2: return {29'b0, control[ch]};
        3: return 32'h0;
        4: return {31'b0, (raw_int[ch] && !control[ch][2])};
        default: return 32'h0;
      endcase
    end else begin
      t_int = 4'h0;
      for (int i = 0; i < 4; i++)
        t_int[i] = raw_int[i] && !control[i][2];
      case (word)
        40: return {28'b0, t_int};
        41: return 32'h0;
        42: return {28'b0, raw_int[3], raw_int[2], raw_int[1], raw_int[0]};
        default: return 32'h0;
      endcase
    end
  endfunction

  // Observe an APB read; returns pre-edge register value and schedules
  // CLEAR/CLEAR_ALL side effects for the next tick.
  function void apb_read(bit [39:0] addr, output bit [31:0] data);
    int ch, word, local_off;
    data = read_reg_now(addr);
    if (!decode(addr, ch, word)) return;
    if (ch >= 0) begin
      local_off = word % 5;
      if (local_off == 3) pending_clear[ch] = 1'b1;
    end else if (word == 41) begin
      for (int i = 0; i < 4; i++) pending_clear[i] = 1'b1;
    end
  endfunction

  // Queue an APB write; takes effect at the next tick after timer updates.
  function void apb_write(bit [39:0] addr, bit [31:0] data);
    int ch, word, local_off;
    if (!decode(addr, ch, word)) return;
    if (ch < 0) return;
    local_off = word % 5;
    if (local_off == 0) begin
      pending_load_wr[ch]   = 1'b1;
      pending_load_data[ch] = data;
    end else if (local_off == 2) begin
      pending_ctrl_wr[ch]   = 1'b1;
      pending_ctrl_data[ch] = data[2:0];
    end
  endfunction

  // Advance one pclk rising edge.
  function void tick();
    for (int ch = 0; ch < 4; ch++) begin
      bit        old_en;
      bit        old_int;
      bit        old_raw;
      bit        old_flop;
      bit        load_en;
      bit        clear_now;
      bit [31:0] new_counter;
      bit        new_int;
      bit        new_raw;

      old_en    = control[ch][0];
      old_int   = interrupt_reg[ch];
      old_raw   = raw_int[ch];
      old_flop  = enable_flop[ch];
      clear_now = pending_clear[ch];

      load_en = (old_en && !old_flop) || (counter[ch] == 32'h0);
      if (load_en)
        new_counter = control[ch][1] ? load_count[ch] : 32'hffff_ffff;
      else if (old_en)
        new_counter = counter[ch] - 32'h1;
      else
        new_counter = counter[ch];

      new_int = (counter[ch] == 32'h0);

      if (!old_en)
        new_raw = 1'b0;
      else if (old_int)
        new_raw = 1'b1;                 // event wins over clear
      else if (clear_now)
        new_raw = 1'b0;
      else
        new_raw = old_raw;

      enable_flop[ch]   = old_en;
      counter[ch]       = new_counter;
      interrupt_reg[ch] = new_int;
      raw_int[ch]       = new_raw;
      pending_clear[ch] = 1'b0;

      if (pending_load_wr[ch]) begin
        load_count[ch]       = pending_load_data[ch];
        pending_load_wr[ch]  = 1'b0;
      end
      if (pending_ctrl_wr[ch]) begin
        control[ch]          = pending_ctrl_data[ch];
        pending_ctrl_wr[ch]  = 1'b0;
      end
    end
  endfunction

  function void tick_n(int unsigned n);
    repeat (n) tick();
  endfunction

  function bit get_irq(int ch);
    if (ch < 0 || ch > 3) return 1'b0;
    return raw_int[ch] && !control[ch][2];
  endfunction

  function bit [3:0] get_timer_int();
    bit [3:0] v;
    for (int i = 0; i < 4; i++) v[i] = get_irq(i);
    return v;
  endfunction

  // Convenience write that is immediately applied on the next edge.
  function void write_and_tick(bit [39:0] addr, bit [31:0] data);
    apb_write(addr, data);
    tick();
  endfunction

  // Convenience read with one edge of settling (matches APB access timing).
  function bit [31:0] read_and_tick(bit [39:0] addr);
    bit [31:0] data;
    apb_read(addr, data);
    tick();
    return data;
  endfunction
endclass
