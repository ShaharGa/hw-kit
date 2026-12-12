module autovcoder_086108 (
  input CLOCK,
  input RESET,
  input [3:0] PUSH_BUTTONS,
  output [1:0] STATE_OUT
);
  reg [1:0] state;
  assign STATE_OUT = state;
  always @(posedge CLOCK) begin
    if (RESET) state <= 2'd0;
    else if (state == 2'd0 || state == 2'd3) begin
      if (PUSH_BUTTONS[1]) state <= 2'd1;
      else if (PUSH_BUTTONS[2]) state <= 2'd2;
    end else begin
      if (PUSH_BUTTONS[0]) state <= 2'd0;
      else if (PUSH_BUTTONS[3]) state <= 2'd3;
    end
  end
endmodule
