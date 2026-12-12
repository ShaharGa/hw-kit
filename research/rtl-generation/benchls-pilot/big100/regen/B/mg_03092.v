module mg_03092 (
  input clk, input reset_n, input in,
  output out
);
  reg state;
  always @(posedge clk or negedge reset_n)
    if (!reset_n) state <= 1'b0; else state <= state ^ in;
  assign out = in;
endmodule
