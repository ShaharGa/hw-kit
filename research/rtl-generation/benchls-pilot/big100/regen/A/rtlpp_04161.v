module rtlpp_04161(CE, CLK, CLR, CEO, Q0, Q1, Q2, Q3, Q4, TC);
input CE, CLK, CLR;
output CEO, TC;
output reg Q0 = 1'b1;
output reg Q1 = 1'b0;
output reg Q2 = 1'b0;
output reg Q3 = 1'b0;
output reg Q4 = 1'b0;
wire j0 = ~(Q1 & Q3 & Q4), k0 = 1'b1;
wire j1 = Q0, k1 = Q0 | (Q3 & Q4);
wire j2 = Q0 & Q1, k2 = Q0 & Q1;
wire j3 = Q0 & Q1 & Q2, k3 = (Q1 & Q4) | (Q0 & Q1 & Q2);
wire j4 = Q0 & Q1 & Q2 & Q3, k4 = Q1 & Q3;
always @(posedge CLK or posedge CLR) begin
  if (CLR) begin
    Q0 <= 1'b1; Q1 <= 1'b0; Q2 <= 1'b0; Q3 <= 1'b0; Q4 <= 1'b0;
  end else if (CE) begin
    Q0 <= (j0 & ~Q0) | (~k0 & Q0);
    Q1 <= (j1 & ~Q1) | (~k1 & Q1);
    Q2 <= (j2 & ~Q2) | (~k2 & Q2);
    Q3 <= (j3 & ~Q3) | (~k3 & Q3);
    Q4 <= (j4 & ~Q4) | (~k4 & Q4);
  end
end
assign TC = ~(Q0 | Q1 | Q2 | Q3 | Q4);
assign CEO = CE & TC;
endmodule
