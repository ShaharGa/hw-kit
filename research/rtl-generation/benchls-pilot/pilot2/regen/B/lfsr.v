module lfsr #(
  parameter LFSR_WIDTH = 31,
  parameter LFSR_POLY = 31'h10000001,
  parameter LFSR_CONFIG = "FIBONACCI",
  parameter LFSR_FEED_FORWARD = 0,
  parameter REVERSE = 0,
  parameter DATA_WIDTH = 8,
  parameter STYLE = "AUTO"
) (
  input  [DATA_WIDTH-1:0] data_in,
  input  [LFSR_WIDTH-1:0] state_in,
  output [DATA_WIDTH-1:0] data_out,
  output [LFSR_WIDTH-1:0] state_out
);
  reg [LFSR_WIDTH-1:0] s;
  reg [DATA_WIDTH-1:0] o;
  reg fb;
  integer k;
  always @* begin
    s = state_in;
    o = {DATA_WIDTH{1'b0}};
    for (k = DATA_WIDTH-1; k >= 0; k = k - 1) begin
      fb = s[30] ^ s[27] ^ data_in[k];
      s = {s[LFSR_WIDTH-2:0], fb};
      o = {o[DATA_WIDTH-2:0], fb};
    end
  end
  assign state_out = s;
  assign data_out = o;
endmodule
