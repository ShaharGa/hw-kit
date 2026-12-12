module origen_143170 (
  input [31:0] a,
  input [31:0] b,
  input cin,
  input [5:0] sel,
  input [23:0] data,
  output [31:0] final_out
);
  wire [31:0] S = a + b + {31'd0, cin};
  wire [3:0] m = (sel == 6'b000001) ? data[3:0] : 4'b0000;
  assign final_out = S ^ {28'd0, m};
endmodule
