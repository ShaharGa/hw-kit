module rtlpp_05528 (
  input clock, input reset,
  input i_v, output reg i_b,
  output reg o_v, input o_b,
  output reg sel_o_d, output reg [1:0] sel_cnt, output reg sel_f,
  input f
);
  localparam START=4'd0, START_T=4'd1, START_E=4'd2, ZEROS=4'd3, ZEROS_T=4'd4,
             ZEROS_T_T=4'd5, ZEROS_T_E=4'd6, ZEROS_E=4'd7, PENDING=4'd8;
  reg [3:0] state, next;
  always @(posedge clock or negedge reset)
    if (!reset) state <= START; else state <= next;
  always @(*) begin
    next = START; i_b = 1'b1; o_v = 1'b0; sel_o_d = 1'b0; sel_cnt = 2'd0; sel_f = 1'b0;
    case (state)
      START: if (i_v) begin next = f ? START_T : START_E; i_b = 1'b0; end
             else next = START;
      START_T: begin next = ZEROS; sel_cnt = 2'd1; end
      START_E: if (!o_b) begin next = START; o_v = 1'b1; end else next = START_E;
      ZEROS: if (i_v) begin next = f ? ZEROS_T : ZEROS_E; i_b = 1'b0; end
             else next = ZEROS;
      ZEROS_T: begin next = f ? ZEROS_T_T : ZEROS_T_E; sel_f = 1'b1; end
      ZEROS_T_T: if (!o_b) begin next = ZEROS; o_v = 1'b1; sel_o_d = 1'b1; sel_cnt = 2'd2; end
                 else next = ZEROS_T_T;
      ZEROS_T_E: begin next = ZEROS; sel_cnt = 2'd3; end
      ZEROS_E: if (!o_b) begin next = PENDING; o_v = 1'b1; sel_o_d = 1'b1; sel_cnt = 2'd2; end
               else next = ZEROS_E;
      PENDING: if (!o_b) begin next = START; o_v = 1'b1; end else next = PENDING;
      default: next = START;
    endcase
  end
endmodule
