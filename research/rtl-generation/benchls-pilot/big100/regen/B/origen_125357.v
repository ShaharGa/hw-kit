module origen_125357 (
  input        clk,
  input  [3:0] parallel_in,
  input        select,
  output [4:0] sum_out
);
  reg [3:0] s, c;
  assign sum_out = {1'b0, s} + {1'b0, c};
  always @(posedge clk) begin
    s <= {s[2:0], parallel_in[3]};
    c <= c + 4'd1;
  end
endmodule
