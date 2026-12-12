module origen_143170(a, b, cin, sel, data, final_out);
input [31:0] a;
input [31:0] b;
input cin;
input [5:0] sel;
input [23:0] data;
output [31:0] final_out;
wire [31:0] sum = a + b + {31'd0, cin};
wire [3:0] m = (sel == 6'b000001) ? data[3:0] : 4'd0;
assign final_out = sum ^ {28'd0, m};
endmodule
