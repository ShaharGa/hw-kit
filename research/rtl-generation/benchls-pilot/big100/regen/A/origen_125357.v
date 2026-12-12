module origen_125357 (
  input  wire       clk,
  input  wire [3:0] parallel_in,
  input  wire       select,
  output wire [4:0] sum_out
);
  reg [3:0] sh;
  reg [3:0] cnt;
  always @(posedge clk) begin
    sh <= {sh[2:0], parallel_in[3]};
    cnt <= cnt + 4'd1;
  end
  assign sum_out = {1'b0, sh} + {1'b0, cnt};
endmodule
