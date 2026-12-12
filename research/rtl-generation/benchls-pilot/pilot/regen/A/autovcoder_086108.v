module autovcoder_086108 (
  input RESET,
  input CLOCK,
  input [3:0] PUSH_BUTTONS,
  output reg [1:0] STATE_OUT
);
  reg [1:0] nxt;
  always @(*) begin
    nxt = STATE_OUT;
    case (STATE_OUT)
      2'd0, 2'd3: if (PUSH_BUTTONS[1]) nxt = 2'd1; else if (PUSH_BUTTONS[2]) nxt = 2'd2;
      default:    if (PUSH_BUTTONS[0]) nxt = 2'd0; else if (PUSH_BUTTONS[3]) nxt = 2'd3;
    endcase
  end
  always @(posedge CLOCK) begin
    if (RESET) STATE_OUT <= 2'd0;
    else STATE_OUT <= nxt;
  end
endmodule
