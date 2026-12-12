module rtlpp_05528 (
  input clock, input reset, input i_v, input o_b, input f,
  output reg i_b, output reg o_v, output reg sel_o_d, output reg sel_f, output reg [1:0] sel_cnt
);
  localparam START=4'd0, START_T=4'd1, START_E=4'd2, ZEROS=4'd3, ZEROS_T=4'd4,
             ZEROS_T_T=4'd5, ZEROS_T_E=4'd6, ZEROS_E=4'd7, PENDING=4'd8;
  reg [3:0] state, nstate;
  always @(posedge clock or negedge reset)
    if (!reset) state <= 4'd0; else state <= nstate;
  always @(*) begin
    i_b = 1'b1; o_v = 1'b0; sel_cnt = 2'd0; sel_o_d = 1'b0; sel_f = 1'b0; nstate = state;
    case (state)
      START: if (i_v) begin i_b = 1'b0; sel_f = 1'b0; nstate = f ? START_T : START_E; end
      START_T: begin sel_cnt = 2'd1; nstate = ZEROS; end
      START_E: if (!o_b) begin o_v = 1'b1; sel_o_d = 1'b0; nstate = START; end
      ZEROS: if (i_v) begin i_b = 1'b0; sel_f = 1'b0; nstate = f ? ZEROS_T : ZEROS_E; end
      ZEROS_T: begin sel_f = 1'b1; nstate = f ? ZEROS_T_T : ZEROS_T_E; end
      ZEROS_T_T: if (!o_b) begin o_v = 1'b1; sel_o_d = 1'b1; sel_cnt = 2'd2; nstate = ZEROS; end
      ZEROS_T_E: begin sel_cnt = 2'd3; nstate = ZEROS; end
      ZEROS_E: if (!o_b) begin o_v = 1'b1; sel_o_d = 1'b1; sel_cnt = 2'd2; nstate = PENDING; end
      PENDING: if (!o_b) begin o_v = 1'b1; sel_o_d = 1'b0; nstate = START; end
      default: nstate = 4'd0;
    endcase
  end
endmodule
