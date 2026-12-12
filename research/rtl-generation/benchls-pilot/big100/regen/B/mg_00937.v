module mg_00937 #(
  parameter DATA_WIDTH = 32,
  parameter ADDR_EXP = 3,
  parameter ADDR_DEPTH = 8
) (
  input             CLK,
  input             RESET,
  input             ENABLE,
  input             FLUSH,
  input      [31:0] DATA_IN,
  input             PUSH,
  input             POP,
  output     [31:0] DATA_OUT,
  output reg        FULL,
  output reg        EMPTY
);
  reg [31:0] mem [0:7];
  reg [3:0] wp, rp;
  wire [3:0] nwp = (wp == 4'd7) ? 4'd0 : wp + 4'd1;
  wire [3:0] nrp = (rp == 4'd7) ? 4'd0 : rp + 4'd1;
  wire aw = (PUSH & ENABLE & ~FLUSH & ~FULL) | (PUSH & POP & ENABLE);
  wire ar = (POP & ENABLE & ~FLUSH & ~EMPTY) | (PUSH & POP & ENABLE);
  assign DATA_OUT = ENABLE ? mem[rp[2:0]] : 32'd0;
  integer k;

  always @(posedge CLK) begin
    if (RESET | ~ENABLE | FLUSH) begin
      wp <= 4'd0; rp <= 4'd0; EMPTY <= 1'b1; FULL <= 1'b0;
      if (RESET | FLUSH)
        for (k = 0; k < 8; k = k + 1) mem[k] <= 32'd0;
    end else begin
      if (aw) begin mem[wp[2:0]] <= DATA_IN; wp <= nwp; end
      if (ar) rp <= nrp;
      if (ar & (nrp == wp)) EMPTY <= 1'b1;
      else if (EMPTY & aw) EMPTY <= 1'b0;
      if (aw & (nwp == rp)) FULL <= 1'b1;
      else if (FULL & ar) FULL <= 1'b0;
    end
  end
endmodule
