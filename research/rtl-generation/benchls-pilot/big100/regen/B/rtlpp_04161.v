module rtlpp_04161 (
  input CLK,
  input CE,
  input CLR,
  output Q0,
  output Q1,
  output Q2,
  output Q3,
  output Q4,
  output TC,
  output CEO
);
  reg [4:0] q;
  initial q = 5'b00001;
  wire a = q[0], b = q[1], c = q[2], d = q[3], e = q[4];
  wire [4:0] J = {a & b & c & d, a & b & c, a & b, a, ~(b & d & e)};
  wire [4:0] K = {b & d, (b & e) | (a & b & c), a & b, a | (d & e), 1'b1};
  wire [4:0] nq = (J & ~K) | (J & K & ~q) | (~J & ~K & q);
  always @(posedge CLK or posedge CLR) begin
    if (CLR) q <= 5'b00001;
    else if (CE) q <= nq;
  end
  assign Q0 = q[0]; assign Q1 = q[1]; assign Q2 = q[2]; assign Q3 = q[3]; assign Q4 = q[4];
  assign TC = ~(|q);
  assign CEO = CE & TC;
endmodule
