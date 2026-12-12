module rtlpp_00967(clk_i, opa_i, opb_i, fract_28_i, exp_i, sign_i, fpu_op_i, rmode_i, output_o, ine_o);
parameter FP_WIDTH = 32;
parameter MUL_SERIAL = 0;
parameter MUL_COUNT = 11;
parameter FRAC_WIDTH = 23;
parameter EXP_WIDTH = 8;
parameter ZERO_VECTOR = 31'd0;
parameter INF = 31'b1111111100000000000000000000000;
parameter QNAN = 31'b1111111110000000000000000000000;
parameter SNAN = 31'b1111111100000000000000000000001;
input clk_i;
input [31:0] opa_i;
input [31:0] opb_i;
input [27:0] fract_28_i;
input [7:0] exp_i;
input sign_i;
input fpu_op_i;
input [1:0] rmode_i;
output reg [31:0] output_o;
output reg ine_o;

wire carry = fract_28_i[27];
reg [5:0] lz;
integer k;
always @(*) begin
  lz = 6'd27;
  for (k = 0; k <= 26; k = k + 1)
    if (fract_28_i[k]) lz = 6'd26 - k;
end
wire [5:0] zeros = carry ? 6'd0 : lz;
wire [9:0] exp10 = {2'b00, exp_i} + {9'd0, carry} - {4'd0, zeros};

reg [5:0] shr1, shl1;
reg [8:0] expo1;
reg [27:0] f1;
always @(posedge clk_i) begin
  if (exp10[9] || (exp10 == 10'd0)) begin
    shr1 <= 6'd0;
    expo1 <= 9'd1;
    shl1 <= (exp_i != 8'd0) ? (exp_i[5:0] - 6'd1) : 6'd0;
  end else if (exp10[8]) begin
    shr1 <= 6'd0;
    shl1 <= 6'd0;
    expo1 <= 9'd255;
  end else begin
    shr1 <= {5'd0, carry};
    shl1 <= zeros;
    expo1 <= exp10[8:0];
  end
  if (shr1 != 6'd0) f1 <= fract_28_i >> shr1;
  else f1 <= fract_28_i << shl1;
end

wire [8:0] expo2 = (f1[27:26] == 2'b00) ? (expo1 - 9'd1) : expo1;
wire sticky = f1[0] | (fract_28_i[0] & fract_28_i[27]);
reg roundup;
always @(*) begin
  case (rmode_i)
    2'd0: roundup = f1[2] & (f1[1] | sticky | f1[3]);
    2'd2: roundup = (f1[2] | f1[1] | sticky) & ~sign_i;
    2'd3: roundup = (f1[2] | f1[1] | sticky) & sign_i;
    default: roundup = 1'b0;
  endcase
end
wire [27:0] frnd = roundup ? (f1 + 28'd8) : f1;
wire shr2 = frnd[27];
wire [8:0] expo3 = (shr2 && (expo2 != 9'd255)) ? (expo2 + 9'd1) : expo2;
wire [27:0] f2 = shr2 ? (frnd >> 1) : frnd;

wire infa = &opa_i[30:23];
wire infb = &opb_i[30:23];
wire nana = infa & (|opa_i[22:0]);
wire nanb = infb & (|opb_i[22:0]);
wire nan_in = nana | nanb;
wire nan_op = infa & infb & (opa_i[31] ^ fpu_op_i ^ opb_i[31]);
wire nan_sign = (nana & nanb) ? sign_i : (nana ? opa_i[31] : opb_i[31]);
wire overflow = (expo3 == 9'd255) & ~(infa | infb);
wire lost = (shr1[0] & fract_28_i[0]) | (shr2 & frnd[0]) | (|f2[2:0]);
wire zero_fract = (fract_28_i == 28'd0);

always @(posedge clk_i) begin
  ine_o <= (lost | overflow) & ~(infa | infb);
  if (nan_in | nan_op) output_o <= {nan_sign, QNAN};
  else if (infa | infb | overflow) output_o <= {sign_i, INF};
  else if (zero_fract) output_o <= {sign_i, ZERO_VECTOR};
  else output_o <= {sign_i, expo3[7:0], f2[25:3]};
end
endmodule
