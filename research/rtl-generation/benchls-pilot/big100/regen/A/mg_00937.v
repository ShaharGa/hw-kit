module mg_00937 #(
  parameter DATA_WIDTH = 32,
  parameter ADDR_EXP = 3,
  parameter ADDR_DEPTH = 8
) (
  input  wire        CLK,
  input  wire        RESET,
  input  wire        ENABLE,
  input  wire        FLUSH,
  input  wire [31:0] DATA_IN,
  input  wire        PUSH,
  input  wire        POP,
  output wire [31:0] DATA_OUT,
  output reg         FULL,
  output reg         EMPTY
);
  reg [31:0] mem [0:7];
  reg [3:0] wp, rp;
  wire [3:0] wp_n = (wp == 4'd7) ? 4'd0 : wp + 4'd1;
  wire [3:0] rp_n = (rp == 4'd7) ? 4'd0 : rp + 4'd1;
  wire wr_ok = PUSH & ENABLE & ((~FLUSH & ~FULL) | POP);
  wire rd_ok = POP & ENABLE & ((~FLUSH & ~EMPTY) | PUSH);
  integer i;
  always @(posedge CLK) begin
    if (RESET || (ENABLE && FLUSH)) begin
      wp <= 4'd0; rp <= 4'd0; EMPTY <= 1'b1; FULL <= 1'b0;
      for (i = 0; i < 8; i = i + 1) mem[i] <= 32'd0;
    end else if (!ENABLE) begin
      wp <= 4'd0; rp <= 4'd0; EMPTY <= 1'b1; FULL <= 1'b0;
    end else begin
      if (wr_ok) begin
        mem[wp[2:0]] <= DATA_IN;
        wp <= wp_n;
      end
      if (rd_ok) rp <= rp_n;
      if (rd_ok && (rp_n == wp)) EMPTY <= 1'b1;
      else if (EMPTY && wr_ok) EMPTY <= 1'b0;
      if (wr_ok && (wp_n == rp)) FULL <= 1'b1;
      else if (FULL && rd_ok) FULL <= 1'b0;
    end
  end
  assign DATA_OUT = ENABLE ? mem[rp[2:0]] : 32'd0;
endmodule
