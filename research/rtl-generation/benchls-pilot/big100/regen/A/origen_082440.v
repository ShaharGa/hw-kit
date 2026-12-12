module origen_082440 #(
  parameter H_ACTIVE = 640, parameter H_FRONT_PORCH = 16, parameter H_SYNC = 96, parameter H_BACK_PORCH = 48,
  parameter H_TOTAL = 800, parameter V_ACTIVE = 480, parameter V_FRONT_PORCH = 10, parameter V_SYNC = 2,
  parameter V_BACK_PORCH = 33, parameter V_TOTAL = 525
) (
  input iCLK, input iRST_N, input [9:0] iRed, input [9:0] iGreen, input [9:0] iBlue,
  output reg [9:0] oVGA_R, output reg [9:0] oVGA_G, output reg [9:0] oVGA_B,
  output reg [9:0] oCurrent_X, output reg [9:0] oCurrent_Y,
  output reg oVGA_HS, output reg oVGA_VS, output oVGA_SYNC, output oVGA_BLANK, output oVGA_CLOCK
);
  reg [9:0] hc, vc;
  wire hact = hc < H_ACTIVE, vact = vc < V_ACTIVE;
  always @(posedge iCLK or negedge iRST_N) begin
    if (!iRST_N) begin
      hc <= 0; vc <= 0; oVGA_R <= 0; oVGA_G <= 0; oVGA_B <= 0; oCurrent_X <= 0; oCurrent_Y <= 0;
      oVGA_HS <= 1'b1; oVGA_VS <= 1'b1;
    end else begin
      if (hc == H_TOTAL-1) begin
        hc <= 0;
        if (vc == V_TOTAL-1) vc <= 0; else vc <= vc + 10'd1;
      end else hc <= hc + 10'd1;
      if (hc == H_ACTIVE+H_FRONT_PORCH-1) oVGA_HS <= 1'b0;
      else if (hc == H_ACTIVE+H_FRONT_PORCH+H_SYNC-1) oVGA_HS <= 1'b1;
      if (vc == V_ACTIVE+V_FRONT_PORCH-1) oVGA_VS <= 1'b0;
      else if (vc == V_ACTIVE+V_FRONT_PORCH+V_SYNC-1) oVGA_VS <= 1'b1;
      oCurrent_X <= hact ? hc : 10'd0;
      oCurrent_Y <= vact ? vc : 10'd0;
      if (hact && vact) begin oVGA_R <= iRed; oVGA_G <= iGreen; oVGA_B <= iBlue; end
      else begin oVGA_R <= 0; oVGA_G <= 0; oVGA_B <= 0; end
    end
  end
  assign oVGA_SYNC = 1'b0;
  assign oVGA_BLANK = ~(hact & vact);
  assign oVGA_CLOCK = iCLK;
endmodule
