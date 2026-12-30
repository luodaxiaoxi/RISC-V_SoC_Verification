// Simple clock and reset generator for the minimal SoC.
//   - per_clk     : AXI/AHB/APB bus clock
//   - pll_cpu_clk : CPU cluster clock
//   - cpu_rst_b   : active-low reset, async assert / sync deassert
module clk_rst_gen(
  input  wire i_pad_clk,
  input  wire i_pad_rst_b,
  output wire per_clk,
  output wire pll_cpu_clk,
  output wire cpu_rst_b
);

  assign per_clk     = i_pad_clk;
  assign pll_cpu_clk = i_pad_clk;

  reg rst_ff1;
  reg rst_ff2;

  always @(posedge i_pad_clk or negedge i_pad_rst_b)
  begin
    if (!i_pad_rst_b) begin
      rst_ff1 <= 1'b0;
      rst_ff2 <= 1'b0;
    end else begin
      rst_ff1 <= 1'b1;
      rst_ff2 <= rst_ff1;
    end
  end

  assign cpu_rst_b = rst_ff2;

endmodule
