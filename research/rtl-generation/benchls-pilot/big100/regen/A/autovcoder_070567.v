module autovcoder_070567 #(
  parameter ADDR_WIDTH = 8,
  parameter DATA_WIDTH = 8,
  parameter MEM_SIZE = 256
) (
  input  wire       clk,
  input  wire       en,
  input  wire       regcke,
  input  wire       we,
  input  wire [7:0] addr,
  input  wire [7:0] din,
  output wire [7:0] dout
);
  (* ram_style = "block" *) reg [7:0] mem [0:255];
  reg [7:0] rdata;
  always @(posedge clk) begin
    if (en) begin
      if (we) begin
        mem[addr] <= din;
        rdata <= din;
      end else
        rdata <= mem[addr];
    end
  end
  assign dout = rdata;
endmodule
