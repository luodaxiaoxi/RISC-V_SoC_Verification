// ============================================================================
// Minimal SoC test-completion mailbox (APB PS3, base 0x1001_6000)
//   0x00 COMPLETION : write captures completion word; read returns last word
//   0x04 CFG        : read-only {test_id, epoch, scenario, 8'hA5}
//                     (cfg_word / cfg_seed are configured by TB backdoor)
//   0x08 SEED       : read-only 32-bit scenario seed
// ============================================================================
module soc_mailbox(
  input  logic        pclk,
  input  logic        presetn,
  input  logic        psel,
  input  logic        penable,
  input  logic        pwrite,
  input  logic [15:0] paddr,
  input  logic [31:0] pwdata,
  output logic [31:0] prdata
);
  reg [31:0] completion_reg;
  reg [31:0] cfg_word;
  reg [31:0] cfg_seed;

  always @(posedge pclk or negedge presetn) begin
    if (!presetn) begin
      completion_reg <= 32'h0;
    end else if (psel && penable && pwrite) begin
      if (paddr[7:2] == 6'd0)
        completion_reg <= pwdata;
    end
  end

  // Same registered-read behavior as the timer APB slave (sampled on SETUP)
  always @(posedge pclk) begin
    if (psel && !pwrite && !penable) begin
      case (paddr[7:2])
        6'd0:    prdata <= completion_reg;
        6'd1:    prdata <= cfg_word;
        6'd2:    prdata <= cfg_seed;
        default: prdata <= 32'h0;
      endcase
    end
  end
endmodule
