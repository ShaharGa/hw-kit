module autovcoder_070567 #(
  parameter ADDR_WIDTH = 8,
  parameter DATA_WIDTH = 8,
  parameter MEM_SIZE = 256,
  parameter RAM_TYPE = "block",
  parameter DOUT_REGS = 0,
  parameter MODE = "WRITE_FIRST",
  parameter FILLMEM = 0,
  parameter FILLMEM_DATA = 0,
  parameter READMEMB = 0,
  parameter READMEMH = 0,
  parameter READMEM_FILE = ""
) (
  input        clk,
  input        en,
  input        regcke,
  input        we,
  input  [7:0] addr,
  input  [7:0] din,
  output [7:0] dout
);
  reg [7:0] mem [0:255];
  reg [7:0] tmp;
  assign dout = tmp;
  always @(posedge clk) begin
    if (en) begin
      if (we) begin
        mem[addr] <= din;
        tmp <= din;
      end else begin
        tmp <= mem[addr];
      end
    end
  end
endmodule
