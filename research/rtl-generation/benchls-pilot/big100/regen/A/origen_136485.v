module origen_136485 (
  input  wire clk_50MHz,
  output reg  clk_100MHz,
  output reg  clk_193MHz,
  output reg  locked
);
  reg [1:0] cnt1 = 2'd0;
  reg [2:0] cnt2 = 3'd0;
  reg [7:0] lock_cnt = 8'd0;
  initial begin clk_100MHz = 1'b0; clk_193MHz = 1'b0; locked = 1'b0; end
  always @(posedge clk_50MHz) begin
    if (cnt1 == 2'd1) begin
      clk_100MHz <= ~clk_100MHz;
      cnt1 <= 2'd0;
    end else
      cnt1 <= cnt1 + 2'd1;
  end
  always @(posedge clk_100MHz) begin
    if (cnt2 == 3'd2) begin
      clk_193MHz <= ~clk_193MHz;
      cnt2 <= 3'd0;
    end else
      cnt2 <= cnt2 + 3'd1;
  end
  always @(posedge clk_50MHz) begin
    if (lock_cnt < 8'd255) begin
      lock_cnt <= lock_cnt + 8'd1;
      locked <= 1'b0;
    end else
      locked <= 1'b1;
  end
endmodule
