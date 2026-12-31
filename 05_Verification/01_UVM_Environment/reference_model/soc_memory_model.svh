// ============================================================================
// Byte-addressable memory model with valid-byte mask (EV-07)
//   - expected content comes from firmware images (.pat) / deterministic init
//   - AXI writes update bytes selected by WSTRB/lane/address
//   - AXI reads compare only valid bytes in the active transfer lanes
//   - activity counts are not used as data-correctness evidence
// ============================================================================
class soc_memory_model extends uvm_object;
  `uvm_object_utils(soc_memory_model)

  bit [7:0] mem[longint unsigned];
  bit       valid[longint unsigned];

  int unsigned bytes_initialized;
  int unsigned bytes_written;
  int unsigned bytes_checked;
  int unsigned mismatches;

  function new(string name = "soc_memory_model");
    super.new(name);
    bytes_initialized = 0;
    bytes_written = 0;
    bytes_checked = 0;
    mismatches    = 0;
  endfunction

  function void clear();
    mem.delete();
    valid.delete();
    bytes_initialized = 0;
    bytes_written = 0;
    bytes_checked = 0;
    mismatches    = 0;
  endfunction

  function void init_byte(longint unsigned addr, bit [7:0] data);
    mem[addr] = data;
    valid[addr] = 1'b1;
    bytes_initialized++;
  endfunction

  function void write_byte(longint unsigned addr, bit [7:0] data);
    mem[addr] = data;
    valid[addr] = 1'b1;
    bytes_written++;
  endfunction

  // Parse Srec2vmem .pat format (@word_index followed by 32-bit hex words).
  // @offset is a 32-bit word index (matches $readmemh into a 32-bit array).
  // Word hex is big-endian display: byte0=word[31:24] is lowest address.
  function void load_pat(string path, bit [39:0] base_addr);
    integer fd;
    string line;
    int unsigned i, n;
    byte c;
    bit [39:0] cur_addr;
    bit [31:0] word;
    int unsigned nib_cnt;
    fd = $fopen(path, "r");
    if (fd == 0) return;
    cur_addr = base_addr;
    while ($fgets(line, fd)) begin
      n = line.len();
      i = 0;
      while (i < n) begin
        c = line.getc(i);
        if (c == "@") begin
          bit [39:0] addr_val = 0;
          i++;
          while (i < n) begin
            byte h = line.getc(i);
            int d = -1;
            if (h >= "0" && h <= "9") d = h - "0";
            else if (h >= "a" && h <= "f") d = h - "a" + 10;
            else if (h >= "A" && h <= "F") d = h - "A" + 10;
            if (d < 0) break;
            addr_val = (addr_val << 4) | d;
            i++;
          end
          cur_addr = base_addr + (addr_val << 2);
        end else if ((c >= "0" && c <= "9") || (c >= "a" && c <= "f") ||
                     (c >= "A" && c <= "F")) begin
          // accumulate one 32-bit hex word
          word = 32'h0;
          nib_cnt = 0;
          while (i < n && nib_cnt < 8) begin
            byte h = line.getc(i);
            int d = -1;
            if (h >= "0" && h <= "9") d = h - "0";
            else if (h >= "a" && h <= "f") d = h - "a" + 10;
            else if (h >= "A" && h <= "F") d = h - "A" + 10;
            if (d < 0) break;
            word = (word << 4) | d;
            nib_cnt++;
            i++;
          end
          if (nib_cnt == 8) begin
            init_byte(cur_addr + 0, word[31:24]);
            init_byte(cur_addr + 1, word[23:16]);
            init_byte(cur_addr + 2, word[15: 8]);
            init_byte(cur_addr + 3, word[ 7: 0]);
            cur_addr = cur_addr + 4;
          end
        end else begin
          i++;
        end
      end
    end
    $fclose(fd);
  endfunction

  function bit [39:0] calc_beat_addr(bit [39:0] start, bit [2:0] size,
                                     bit [1:0] burst, bit [7:0] len,
                                     int unsigned beat);
    longint unsigned bytes;
    longint unsigned total;
    longint unsigned base;
    longint unsigned off;
    bytes = 64'd1 << size;
    if (burst == 2'b00) return start;                    // FIXED
    if (burst == 2'b10) begin                            // WRAP
      total = bytes * (int'(len) + 1);
      base = (start / total) * total;
      off = ((start - base) + bytes * beat) % total;
      return base + off;
    end
    return start + bytes * beat;                         // INCR
  endfunction

  function void apply_write(axi_item tr);
    for (int unsigned b = 0; b < tr.data.size(); b++) begin
      bit [39:0] beat_addr;
      longint unsigned aligned_base;
      bit [15:0] strb;
      if (b >= tr.strb.size()) break;
      beat_addr = calc_beat_addr(tr.addr, tr.size, tr.burst, tr.len, b);
      aligned_base = (longint'(beat_addr) >> 4) << 4;
      strb = tr.strb[b];
      for (int unsigned lane = 0; lane < 16; lane++) begin
        if (strb[lane])
          write_byte(aligned_base + lane, tr.data[b][lane*8 +: 8]);
      end
    end
  endfunction

  function int unsigned check_read(axi_item tr, output string msg);
    int unsigned mism = 0;
    msg = "";
    for (int unsigned b = 0; b < tr.data.size(); b++) begin
      bit [39:0] beat_addr;
      longint unsigned aligned_base;
      int unsigned nbytes;
      int unsigned start_lane;
      beat_addr = calc_beat_addr(tr.addr, tr.size, tr.burst, tr.len, b);
      aligned_base = (longint'(beat_addr) >> 4) << 4;
      nbytes = 1 << tr.size;
      start_lane = beat_addr[3:0];
      for (int unsigned k = 0; k < nbytes; k++) begin
        int unsigned lane = start_lane + k;
        longint unsigned a;
        bit [7:0] got, exp;
        if (lane >= 16) continue;
        a = aligned_base + lane;
        if (!valid.exists(a)) continue;          // uninitialized byte: valid mask
        if (!valid[a]) continue;
        got = tr.data[b][lane*8 +: 8];
        exp = mem[a];
        bytes_checked++;
        if (got !== exp) begin
          mism++;
          mismatches++;
          if (msg.len() < 800)
            msg = {msg, $sformatf(
              " addr=0x%010h beat=%0d lane=%0d exp=0x%02h got=0x%02h;",
              a, b, lane, exp, got)};
        end
      end
    end
    return mism;
  endfunction
endclass
