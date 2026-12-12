module lfsr #(
  parameter LFSR_WIDTH = 31,
  parameter LFSR_POLY = 31'h10000001,
  parameter LFSR_CONFIG = "FIBONACCI",
  parameter LFSR_FEED_FORWARD = 0,
  parameter REVERSE = 0,
  parameter DATA_WIDTH = 8,
  parameter STYLE = "AUTO"
) (
  input  wire [7:0]  data_in,
  input  wire [30:0] state_in,
  output wire [7:0]  data_out,
  output wire [30:0] state_out
);
  assign data_out  = state_in[30:23] ^ state_in[27:20] ^ data_in;
  assign state_out = {state_in[22:0], data_out};
endmodule
