module rtlpp_10857 (
  input clk,
  input [1:0] ir_in,
  input [37:0] sr,
  input vs_udr,
  input vs_uir,
  output reg [37:0] jdo,
  output take_action_ocimem_a,
  output take_no_action_ocimem_a,
  output take_action_ocimem_b,
  output take_action_break_a,
  output take_no_action_break_a,
  output take_action_break_b,
  output take_no_action_break_b,
  output take_action_break_c,
  output take_no_action_break_c,
  output take_action_tracectrl
);
  reg du, du2, upd, ena, di, di2, jx;
  reg [1:0] ir;
  always @(posedge clk) begin
    du <= vs_udr; du2 <= du; upd <= du & ~du2; ena <= upd;
    di <= vs_uir; di2 <= di; jx <= di & ~di2;
    if (jx) ir <= ir_in;
    if (upd) jdo <= sr;
  end
  wire A = ena & (ir == 2'b00);
  wire B = ena & (ir == 2'b10);
  assign take_action_ocimem_a = A & ~jdo[35] & jdo[34];
  assign take_no_action_ocimem_a = A & ~jdo[35] & ~jdo[34];
  assign take_action_ocimem_b = A & jdo[35];
  assign take_action_break_a = B & ~jdo[36] & jdo[37];
  assign take_no_action_break_a = B & ~jdo[36] & ~jdo[37];
  assign take_action_break_b = B & jdo[36] & ~jdo[35] & jdo[37];
  assign take_no_action_break_b = B & jdo[36] & ~jdo[35] & ~jdo[37];
  assign take_action_break_c = B & jdo[36] & jdo[35] & jdo[37];
  assign take_no_action_break_c = B & jdo[36] & jdo[35] & ~jdo[37];
  assign take_action_tracectrl = ena & (ir == 2'b11) & jdo[15];
endmodule
