module rtlpp_05538 (
  input clk, input rst, input RegWrite,
  input [4:0] Rs1_addr, input [4:0] Rs2_addr, input [4:0] Wt_addr,
  input [31:0] Wt_data,
  output [31:0] Rs1_data, output [31:0] Rs2_data,
  output [31:0] x0,
  output [31:0] ra,
  output [31:0] sp,
  output [31:0] gp,
  output [31:0] tp,
  output [31:0] t0,
  output [31:0] t1,
  output [31:0] t2,
  output [31:0] s0,
  output [31:0] s1,
  output [31:0] a0,
  output [31:0] a1,
  output [31:0] a2,
  output [31:0] a3,
  output [31:0] a4,
  output [31:0] a5,
  output [31:0] a6,
  output [31:0] a7,
  output [31:0] s2,
  output [31:0] s3,
  output [31:0] s4,
  output [31:0] s5,
  output [31:0] s6,
  output [31:0] s7,
  output [31:0] s8,
  output [31:0] s9,
  output [31:0] s10,
  output [31:0] s11,
  output [31:0] t3,
  output [31:0] t4,
  output [31:0] t5,
  output [31:0] t6
);
  reg [31:0] R [0:31];
  integer k;
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      for (k = 0; k < 32; k = k + 1) R[k] <= 32'd0;
    end else if (RegWrite) R[Wt_addr] <= Wt_data;
  end
  assign Rs1_data = R[Rs1_addr];
  assign Rs2_data = R[Rs2_addr];
  assign x0 = R[0];
  assign ra = R[1];
  assign sp = R[2];
  assign gp = R[3];
  assign tp = R[4];
  assign t0 = R[5];
  assign t1 = R[6];
  assign t2 = R[7];
  assign s0 = R[8];
  assign s1 = R[9];
  assign a0 = R[10];
  assign a1 = R[11];
  assign a2 = R[12];
  assign a3 = R[13];
  assign a4 = R[14];
  assign a5 = R[15];
  assign a6 = R[16];
  assign a7 = R[17];
  assign s2 = R[18];
  assign s3 = R[19];
  assign s4 = R[20];
  assign s5 = R[21];
  assign s6 = R[22];
  assign s7 = R[23];
  assign s8 = R[24];
  assign s9 = R[25];
  assign s10 = R[26];
  assign s11 = R[27];
  assign t3 = R[28];
  assign t4 = R[29];
  assign t5 = R[30];
  assign t6 = R[31];
endmodule
