module rtlpp_05538 (
  input clk, input rst, input RegWrite, input [4:0] Rs1_addr, input [4:0] Rs2_addr, input [4:0] Wt_addr,
  input [31:0] Wt_data, output [31:0] Rs1_data, output [31:0] Rs2_data,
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
  reg [31:0] regs [0:31];
  integer i;
  always @(posedge clk or posedge rst) begin
    if (rst) begin for (i = 0; i < 32; i = i + 1) regs[i] <= 32'd0; end
    else if (RegWrite) regs[Wt_addr] <= Wt_data;
  end
  assign Rs1_data = regs[Rs1_addr];
  assign Rs2_data = regs[Rs2_addr];
  assign x0 = regs[0];
  assign ra = regs[1];
  assign sp = regs[2];
  assign gp = regs[3];
  assign tp = regs[4];
  assign t0 = regs[5];
  assign t1 = regs[6];
  assign t2 = regs[7];
  assign s0 = regs[8];
  assign s1 = regs[9];
  assign a0 = regs[10];
  assign a1 = regs[11];
  assign a2 = regs[12];
  assign a3 = regs[13];
  assign a4 = regs[14];
  assign a5 = regs[15];
  assign a6 = regs[16];
  assign a7 = regs[17];
  assign s2 = regs[18];
  assign s3 = regs[19];
  assign s4 = regs[20];
  assign s5 = regs[21];
  assign s6 = regs[22];
  assign s7 = regs[23];
  assign s8 = regs[24];
  assign s9 = regs[25];
  assign s10 = regs[26];
  assign s11 = regs[27];
  assign t3 = regs[28];
  assign t4 = regs[29];
  assign t5 = regs[30];
  assign t6 = regs[31];
endmodule
