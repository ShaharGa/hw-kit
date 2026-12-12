module rtlpp_04182 (
  input clk,
  input RSTn,
  input clk_en,
  input shift_en,
  input ser_in,
  input clear_syndrom,
  output valid,
  output [12:0] data
);
  reg [11:0] sr;
  reg [3:0] y;
  wire x = ser_in;
  always @(posedge clk or negedge RSTn) begin
    if (!RSTn) begin
      sr <= 12'd0; y <= 4'd0;
    end else if (clk_en) begin
      if (shift_en) sr <= {sr[10:0], x};
      if (clear_syndrom) y <= 4'd0;
      else y <= {y[0] ^ x, y[3] ^ y[0] ^ x, y[2], y[1] ^ x};
    end
  end
  assign valid = (y == 4'd0);
  assign data = {valid, sr};
endmodule
