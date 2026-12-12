module mg_08758 #(
  parameter To_Tick = 18'h0A2,
  parameter NES_Init = 6'd1, Latch_ON_1 = 6'd2, Latch_ON_2 = 6'd3, Latch_OFF = 6'd4,
  parameter ButtonB_ON = 6'd5, ButtonB_OFF = 6'd6, ButtonSelect_ON = 6'd7, ButtonSelect_OFF = 6'd8,
  parameter ButtonStart_ON = 6'd9, ButtonStart_OFF = 6'd10, ButtonUp_ON = 6'd11, ButtonUp_OFF = 6'd12,
  parameter ButtonDown_ON = 6'd13, ButtonDown_OFF = 6'd14, ButtonLeft_ON = 6'd15, ButtonLeft_OFF = 6'd16,
  parameter ButtonRight_ON = 6'd17, ButtonRight_OFF = 6'd18
) (
  input CLOCK, input DATA,
  output LATCH, output PULSE, output [7:0] BUTTONS
);
  reg [17:0] prescaler = 18'd0;
  reg nes_clock = 1'b0;
  reg latch = 1'b0, pulse = 1'b0;
  reg [5:0] states = 6'd1;
  reg [7:0] buttons = 8'd0;
  always @(posedge CLOCK) begin
    if (prescaler < To_Tick) prescaler <= prescaler + 18'd1; else prescaler <= 18'd0;
    if (prescaler == 18'd0) nes_clock <= ~nes_clock;
  end
  always @(posedge nes_clock) begin
    case (states)
      6'd1: begin states <= 6'd2; latch <= 1'b0; pulse <= 1'b0; end
      6'd2: begin states <= 6'd3; latch <= 1'b1; pulse <= 1'b0; end
      6'd3: begin states <= 6'd4; latch <= 1'b1; pulse <= 1'b0; end
      6'd4: begin states <= 6'd5; latch <= 1'b0; pulse <= 1'b0; buttons[0] <= ~DATA; end
      6'd5: begin states <= 6'd6; pulse <= 1'b1; end
      6'd6: begin states <= 6'd7; pulse <= 1'b0; buttons[1] <= ~DATA; end
      6'd7: begin states <= 6'd8; pulse <= 1'b1; end
      6'd8: begin states <= 6'd9; pulse <= 1'b0; buttons[2] <= ~DATA; end
      6'd9: begin states <= 6'd10; pulse <= 1'b1; end
      6'd10: begin states <= 6'd11; pulse <= 1'b0; buttons[3] <= ~DATA; end
      6'd11: begin states <= 6'd12; pulse <= 1'b1; end
      6'd12: begin states <= 6'd13; pulse <= 1'b0; buttons[4] <= ~DATA; end
      6'd13: begin states <= 6'd14; pulse <= 1'b1; end
      6'd14: begin states <= 6'd15; pulse <= 1'b0; buttons[5] <= ~DATA; end
      6'd15: begin states <= 6'd16; pulse <= 1'b1; end
      6'd16: begin states <= 6'd17; pulse <= 1'b0; buttons[6] <= ~DATA; end
      6'd17: begin states <= 6'd18; pulse <= 1'b1; end
      6'd18: begin states <= 6'd2; pulse <= 1'b0; buttons[7] <= ~DATA; end
      default: ;
    endcase
  end
  assign LATCH = latch; assign PULSE = pulse; assign BUTTONS = buttons;
endmodule
