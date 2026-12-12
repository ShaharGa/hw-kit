module mg_08758 #(parameter To_Tick = 18'hA2) (
  output LATCH, input DATA, output PULSE, input CLOCK, output [7:0] BUTTONS
);
  reg [17:0] prescaler = 18'd0;
  reg nes_clock = 1'b0;
  reg [5:0] state = 6'd1;
  reg [7:0] buttons;
  reg latch = 1'b0, pulse = 1'b0;
  always @(posedge CLOCK) begin
    if (prescaler < To_Tick) prescaler <= prescaler + 18'd1; else prescaler <= 18'd0;
    if (prescaler == 18'd0) nes_clock <= ~nes_clock;
  end
  always @(posedge nes_clock) begin
    case (state)
      6'd1: begin latch <= 1'b0; pulse <= 1'b0; state <= 6'd2; end
      6'd2: begin latch <= 1'b1; pulse <= 1'b0; state <= 6'd3; end
      6'd3: begin latch <= 1'b1; pulse <= 1'b0; state <= 6'd4; end
      6'd4: begin latch <= 1'b0; pulse <= 1'b0; buttons[0] <= ~DATA; state <= 6'd5; end
      6'd5, 6'd7, 6'd9, 6'd11, 6'd13, 6'd15, 6'd17: begin pulse <= 1'b1; state <= state + 6'd1; end
      6'd6:  begin pulse <= 1'b0; buttons[1] <= ~DATA; state <= 6'd7; end
      6'd8:  begin pulse <= 1'b0; buttons[2] <= ~DATA; state <= 6'd9; end
      6'd10: begin pulse <= 1'b0; buttons[3] <= ~DATA; state <= 6'd11; end
      6'd12: begin pulse <= 1'b0; buttons[4] <= ~DATA; state <= 6'd13; end
      6'd14: begin pulse <= 1'b0; buttons[5] <= ~DATA; state <= 6'd15; end
      6'd16: begin pulse <= 1'b0; buttons[6] <= ~DATA; state <= 6'd17; end
      6'd18: begin pulse <= 1'b0; buttons[7] <= ~DATA; state <= 6'd2; end
      default: ;
    endcase
  end
  assign LATCH = latch; assign PULSE = pulse; assign BUTTONS = buttons;
endmodule
