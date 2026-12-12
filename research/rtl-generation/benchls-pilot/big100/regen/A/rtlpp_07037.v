module rtlpp_07037 #(
  parameter M = 18,
  parameter N = 18,
  parameter K = 1,
  parameter ITER = 18,
  parameter K2 = 1
) (
  input  wire          clock,
  input  wire          reset,
  input  wire          start,
  input  wire [17:0]   A,
  input  wire [17:0]   B,
  output wire          ready,
  output wire [35:0]   R
);
  localparam INI = 2'd0, LOAD = 2'd1, CALC = 2'd2, READY = 2'd3;
  reg [1:0] state;
  reg [17:0] Ai, Bi, RA, RB;
  reg [18:0] H;
  reg [7:0] Q;
  wire [18:0] term0 = RB[0] ? {RA[17], RA} : 19'd0;
  wire [18:0] term = (Q == 8'd18) ? (~term0 + 19'd1) : term0;
  wire [18:0] S = term + {H[17], H[17:0]};
  assign ready = (state == INI) || (state == READY);
  assign R = {H[17:0], RB};
  always @(posedge clock) begin
    if (reset) state <= INI;
    else case (state)
      INI:   if (start) state <= LOAD;
      LOAD:  state <= CALC;
      CALC:  if (Q == 8'd18) state <= INI;
      READY: if (!start) state <= INI;
    endcase
  end
  always @(posedge clock) begin
    if (reset) begin
      Ai <= 18'd0; Bi <= 18'd0;
    end else if (start && state != LOAD) begin
      Ai <= A; Bi <= B;
    end
  end
  always @(posedge clock) begin
    if (reset) begin
      RA <= 18'd0; RB <= 18'd0; H <= 19'd0;
    end else if (state == LOAD) begin
      RA <= Ai; RB <= Bi; H <= 19'd0; Q <= 8'd1;
    end else if (state == CALC) begin
      H <= {S[18], S[18:1]};
      RB <= {S[0], RB[17:1]};
      Q <= Q + 8'd1;
    end
  end
endmodule
