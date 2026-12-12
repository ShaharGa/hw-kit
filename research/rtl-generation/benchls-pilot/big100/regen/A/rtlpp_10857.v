module rtlpp_10857(clk, ir_in, sr, vs_udr, vs_uir, jdo,
  take_action_break_a, take_action_break_b, take_action_break_c, take_action_ocimem_a, take_action_ocimem_b,
  take_action_tracectrl, take_no_action_break_a, take_no_action_break_b, take_no_action_break_c, take_no_action_ocimem_a);
input clk;
input [1:0] ir_in;
input [37:0] sr;
input vs_udr;
input vs_uir;
output reg [37:0] jdo;
output take_action_break_a, take_action_break_b, take_action_break_c, take_action_ocimem_a, take_action_ocimem_b;
output take_action_tracectrl, take_no_action_break_a, take_no_action_break_b, take_no_action_break_c, take_no_action_ocimem_a;
reg s_udr, s_uir, s2_udr, s2_uir, upd, ena, jxuir;
reg [1:0] ir;
always @(posedge clk) begin
  s_udr <= vs_udr;
  s_uir <= vs_uir;
  s2_udr <= s_udr;
  s2_uir <= s_uir;
  upd <= s_udr & ~s2_udr;
  ena <= upd;
  jxuir <= s_uir & ~s2_uir;
  if (jxuir) ir <= ir_in;
  if (upd) jdo <= sr;
end
wire ir0 = ena & (ir == 2'd0);
wire ir2 = ena & (ir == 2'd2);
wire ir3 = ena & (ir == 2'd3);
assign take_action_ocimem_a = ir0 & ~jdo[35] & jdo[34];
assign take_no_action_ocimem_a = ir0 & ~jdo[35] & ~jdo[34];
assign take_action_ocimem_b = ir0 & jdo[35];
assign take_action_break_a = ir2 & ~jdo[36] & jdo[37];
assign take_no_action_break_a = ir2 & ~jdo[36] & ~jdo[37];
assign take_action_break_b = ir2 & jdo[36] & ~jdo[35] & jdo[37];
assign take_no_action_break_b = ir2 & jdo[36] & ~jdo[35] & ~jdo[37];
assign take_action_break_c = ir2 & jdo[36] & jdo[35] & jdo[37];
assign take_no_action_break_c = ir2 & jdo[36] & jdo[35] & ~jdo[37];
assign take_action_tracectrl = ir3 & jdo[15];
endmodule
