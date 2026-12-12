module rtlpp_00967 #(
  parameter FP_WIDTH = 32,
  parameter FRAC_WIDTH = 23,
  parameter EXP_WIDTH = 8
) (
  input clk_i,
  input [31:0] opa_i,
  input [31:0] opb_i,
  input [27:0] fract_28_i,
  input [7:0] exp_i,
  input sign_i,
  input fpu_op_i,
  input [1:0] rmode_i,
  output reg [31:0] output_o,
  output reg ine_o
);
  wire [27:0] F = fract_28_i;
  wire [7:0] E = exp_i;

  reg [5:0] lz;
  integer k;
  always @(*) begin
    lz = 6'd27;
    for (k = 0; k <= 26; k = k + 1)
      if (F[k]) lz = 6'd26 - k;
  end
  wire carry = F[27];
  wire [5:0] Z = carry ? 6'd0 : lz;
  wire [9:0] e10 = {2'b00, E} + {9'd0, carry} - {4'd0, Z};

  reg [5:0] shr1, shl1;
  reg [8:0] x1;
  reg [27:0] f1;

  always @(posedge clk_i) begin
    if (shr1 != 6'd0) f1 <= F >> shr1;
    else f1 <= F << shl1;
    if (e10[9] || e10 == 10'd0) begin
      shr1 <= 6'd0;
      shl1 <= (E != 8'd0) ? (E[5:0] - 6'd1) : 6'd0;
      x1 <= 9'd1;
    end else if (e10[8]) begin
      shr1 <= 6'd0; shl1 <= 6'd0; x1 <= 9'h0FF;
    end else begin
      shr1 <= {5'd0, carry}; shl1 <= Z; x1 <= e10[8:0];
    end
  end

  wire [8:0] x2 = (f1[27:26] == 2'b00) ? (x1 - 9'd1) : x1;
  wire sticky = f1[0] | (F[0] & F[27]);
  wire orr = f1[2] | f1[1] | sticky;
  reg ru;
  always @(*) begin
    case (rmode_i)
      2'b00: ru = f1[2] & (f1[1] | sticky | f1[3]);
      2'b01: ru = 1'b0;
      2'b10: ru = orr & ~sign_i;
      default: ru = orr & sign_i;
    endcase
  end
  wire [27:0] r = ru ? (f1 + 28'd8) : f1;
  wire shr2 = r[27];
  wire [8:0] x3 = (shr2 && x2 != 9'h0FF) ? (x2 + 9'd1) : x2;
  wire [27:0] f2 = shr2 ? (r >> 1) : r;
  wire infa = opa_i[30:23] == 8'hFF;
  wire infb = opb_i[30:23] == 8'hFF;
  wire nan_a = infa & (opa_i[22:0] != 0);
  wire nan_b = infb & (opb_i[22:0] != 0);
  wire nan_op = infa & infb & (opa_i[31] ^ fpu_op_i ^ opb_i[31]);
  wire nan_sign = (nan_a & nan_b) ? sign_i : nan_a ? opa_i[31] : opb_i[31];
  wire lost = (shr1[0] & F[0]) | (shr2 & r[0]) | (f2[2:0] != 3'd0);
  wire ovf = (x3 == 9'h0FF) & ~(infa | infb);
  wire ine = (lost | ovf) & ~(infa | infb);
  wire zero = F == 28'd0;

  always @(posedge clk_i) begin
    ine_o <= ine;
    if (nan_a | nan_b | nan_op) output_o <= {nan_sign, 31'h7FC00000};
    else if (infa | infb | ovf) output_o <= {sign_i, 31'h7F800000};
    else if (zero) output_o <= {sign_i, 31'd0};
    else output_o <= {sign_i, x3[7:0], f2[25:3]};
  end
endmodule
