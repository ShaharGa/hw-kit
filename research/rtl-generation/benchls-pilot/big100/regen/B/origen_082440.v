module origen_082440 #(
  parameter H_ACTIVE = 640, H_FRONT_PORCH = 16, H_SYNC = 96, H_BACK_PORCH = 48, H_TOTAL = 800,
  parameter V_ACTIVE = 480, V_FRONT_PORCH = 10, V_SYNC = 2, V_BACK_PORCH = 33, V_TOTAL = 525
) (
  input iCLK, input iRST_N,
  input [9:0] iRed, input [9:0] iGreen, input [9:0] iBlue,
  output reg [9:0] oVGA_R, output reg [9:0] oVGA_G, output reg [9:0] oVGA_B,
  output reg oVGA_HS, output reg oVGA_VS,
  output oVGA_SYNC, output oVGA_BLANK, output oVGA_CLOCK,
  output reg [9:0] oCurrent_X, output reg [9:0] oCurrent_Y
);
  reg [9:0] H, V;
  wire act = (H < H_ACTIVE) && (V < V_ACTIVE);
  always @(posedge iCLK or negedge iRST_N) begin
    if (!iRST_N) begin
      H <= 10'd0; V <= 10'd0; oVGA_HS <= 1'b1; oVGA_VS <= 1'b1;
      oCurrent_X <= 10'd0; oCurrent_Y <= 10'd0; oVGA_R <= 10'd0; oVGA_G <= 10'd0; oVGA_B <= 10'd0;
    end else begin
      if (H == H_TOTAL - 1) begin
        H <= 10'd0;
        if (V == V_TOTAL - 1) V <= 10'd0; else V <= V + 10'd1;
      end else H <= H + 10'd1;
      if (H == H_ACTIVE + H_FRONT_PORCH - 1) oVGA_HS <= 1'b0;
      else if (H == H_ACTIVE + H_FRONT_PORCH + H_SYNC - 1) oVGA_HS <= 1'b1;
      if (V == V_ACTIVE + V_FRONT_PORCH - 1) oVGA_VS <= 1'b0;
      else if (V == V_ACTIVE + V_FRONT_PORCH + V_SYNC - 1) oVGA_VS <= 1'b1;
      oCurrent_X <= (H < H_ACTIVE) ? H : 10'd0;
      oCurrent_Y <= (V < V_ACTIVE) ? V : 10'd0;
      if (act) begin oVGA_R <= iRed; oVGA_G <= iGreen; oVGA_B <= iBlue; end
      else begin oVGA_R <= 10'd0; oVGA_G <= 10'd0; oVGA_B <= 10'd0; end
    end
  end
  assign oVGA_SYNC = 1'b0;
  assign oVGA_BLANK = (H >= H_ACTIVE) || (V >= V_ACTIVE);
  assign oVGA_CLOCK = iCLK;
endmodule
