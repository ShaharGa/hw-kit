module origen_136485 (
  input  clk_50MHz,
  output clk_100MHz,
  output clk_193MHz,
  output locked
);
  reg [1:0] ca = 2'd0;
  reg       a  = 1'b0;
  reg [2:0] cb = 3'd0;
  reg       b  = 1'b0;
  reg [7:0] lc = 8'd0;
  reg       l  = 1'b0;
  assign clk_100MHz = a;
  assign clk_193MHz = b;
  assign locked = l;

  always @(posedge clk_50MHz) begin
    if (ca == 2'd1) begin ca <= 2'd0; a <= ~a; end
    else ca <= ca + 2'd1;
    if (lc < 8'd255) begin lc <= lc + 8'd1; l <= 1'b0; end
    else l <= 1'b1;
  end

  always @(posedge a) begin
    if (cb == 3'd2) begin cb <= 3'd0; b <= ~b; end
    else cb <= cb + 3'd1;
  end
endmodule
