module rtlpp_00751 (
  input [31:0] i_data_A,
  input [31:0] i_data_B,
  input [3:0] i_alu_control,
  output reg [31:0] o_result,
  output o_zero_flag
);
  wire [4:0] n = i_data_A[4:0];
  wire [5:0] nc = 6'd32 - {1'b0, n};
  always @(*) begin
    case (i_alu_control)
      4'b0000: o_result = i_data_A & i_data_B;
      4'b0001: o_result = i_data_A | i_data_B;
      4'b0010: o_result = i_data_A + i_data_B;
      4'b0011: o_result = i_data_A ^ i_data_B;
      4'b0100: o_result = ~(i_data_A | i_data_B);
      4'b0110: o_result = i_data_A - i_data_B;
      4'b0111: o_result = (i_data_A < i_data_B) ? 32'd1 : 32'd0;
      4'b1000: o_result = i_data_B << n;
      4'b1001: o_result = i_data_B >> n;
      4'b1010: o_result = (i_data_B << n) | (i_data_B >> nc);
      4'b1011: o_result = (i_data_B >> n) | (i_data_B << nc);
      4'b1100: o_result = $signed(i_data_B) >>> n;
      default: o_result = 32'bx;
    endcase
  end
  assign o_zero_flag = (o_result == 32'd0);
endmodule
