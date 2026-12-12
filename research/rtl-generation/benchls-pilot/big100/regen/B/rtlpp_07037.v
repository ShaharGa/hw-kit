module rtlpp_07037 #(
  parameter M = 18,
  parameter N = 18,
  parameter K = 1
) (
  input         clock,
  input         reset,
  input         start,
  input  [17:0] A,
  input  [17:0] B,
  output        ready,
  output [35:0] R
);
  localparam INI = 2'd0, LOAD = 2'd1, CALC = 2'd2, READY = 2'd3;
  reg [1:0] STATE;
  reg [17:0] Ai, Bi, Ar, Bq;
  reg [18:0] H;
  reg [7:0] Q;
  wire loadA = (STATE == LOAD);
  wire calc  = (STATE == CALC);
  wire [18:0] ax = Bq[0] ? {Ar[17], Ar} : 19'd0;
  wire [18:0] mult = (Q != 8'd18) ? ax : (19'd0 - ax);
  wire [18:0] s = mult + {H[17], H[17:0]};
  assign ready = (STATE == INI) | (STATE == READY);
  assign R = {H[17:0], Bq};

  always @(posedge clock) begin
    if (reset) begin
      STATE <= INI; Ai <= 18'd0; Bi <= 18'd0; Ar <= 18'd0; H <= 19'd0; Bq <= 18'd0;
    end else begin
      if (start & ~loadA) begin Ai <= A; Bi <= B; end
      if (loadA) begin
        Ar <= Ai; H <= 19'd0; Bq <= Bi; Q <= 8'd1;
      end else if (calc) begin
        H <= {s[18], s[18:1]};
        Bq <= {s[0], Bq[17:1]};
        Q <= Q + 8'd1;
      end
      case (STATE)
        INI:  STATE <= start ? LOAD : INI;
        LOAD: STATE <= CALC;
        CALC: STATE <= (Q == 8'd18) ? INI : CALC;
        READY: STATE <= start ? READY : INI;
      endcase
    end
  end
endmodule
