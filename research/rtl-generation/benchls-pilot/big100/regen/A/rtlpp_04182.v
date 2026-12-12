module rtlpp_04182(clk, ser_in, shift_en, RSTn, clear_syndrom, clk_en, data, valid);
input clk, ser_in, shift_en, RSTn, clear_syndrom, clk_en;
output [12:0] data;
output valid;
reg [11:0] shift_reg;
reg [3:0] s;
always @(posedge clk or negedge RSTn) begin
  if (!RSTn) begin
    shift_reg <= 12'd0; s <= 4'd0;
  end else if (clk_en) begin
    if (shift_en) shift_reg <= {shift_reg[10:0], ser_in};
    if (clear_syndrom) s <= 4'd0;
    else s <= {s[0] ^ ser_in, s[3] ^ s[0] ^ ser_in, s[2], s[1] ^ ser_in};
  end
end
assign valid = (s == 4'd0);
assign data = {valid, shift_reg};
endmodule
