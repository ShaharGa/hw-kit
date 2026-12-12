module mg_04469 (
  input clk,
  input reset_n,
  input [3:0] units,
  input [3:0] tens,
  input [3:0] hundreds,
  input [3:0] thousands,
  output reg [2:0] digit_select,
  output reg [3:0] data,
  output decimal_point
);
  reg [1:0] state;
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) state <= 2'd0;
    else state <= state + 2'd1;
  end
  always @(*) begin
    case (state)
      2'd0: begin digit_select = 3'b000; data = units; end
      2'd1: begin digit_select = 3'b001; data = tens; end
      2'd2: begin digit_select = 3'b011; data = hundreds; end
      default: begin digit_select = 3'b100; data = thousands; end
    endcase
  end
  assign decimal_point = (state != 2'd3);
endmodule
