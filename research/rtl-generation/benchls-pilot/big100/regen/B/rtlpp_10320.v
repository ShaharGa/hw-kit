module rtlpp_10320 #(
  parameter word_size_in = 8,
  parameter word_size_out = 20
) (
  input clk,
  input reset,
  input signed [7:0] X,
  output reg signed [19:0] Y
);
  wire signed [19:0] SCM_0 = -(20'sd1 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_1 = (20'sd0 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_2 = (20'sd5 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_3 = (20'sd9 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_4 = (20'sd1 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_5 = -(20'sd22 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_6 = -(20'sd37 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_7 = -(20'sd9 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_8 = (20'sd77 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_9 = (20'sd187 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_10 = (20'sd253 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_11 = (20'sd229 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_12 = (20'sd133 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_13 = (20'sd27 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_14 = -(20'sd31 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_15 = -(20'sd33 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_16 = -(20'sd9 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_17 = (20'sd7 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_18 = (20'sd8 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_19 = (20'sd2 * $signed({{12{X[7]}}, X}));
  wire signed [19:0] SCM_20 = -(20'sd1 * $signed({{12{X[7]}}, X}));
  reg signed [19:0] MAC_0;
  reg signed [19:0] MAC_1;
  reg signed [19:0] MAC_2;
  reg signed [19:0] MAC_3;
  reg signed [19:0] MAC_4;
  reg signed [19:0] MAC_5;
  reg signed [19:0] MAC_6;
  reg signed [18:0] MAC_7;
  reg signed [18:0] MAC_8;
  reg signed [18:0] MAC_9;
  reg signed [18:0] MAC_10;
  reg signed [17:0] MAC_11;
  reg signed [16:0] MAC_12;
  reg signed [15:0] MAC_13;
  reg signed [15:0] MAC_14;
  reg signed [14:0] MAC_15;
  reg signed [13:0] MAC_16;
  reg signed [13:0] MAC_17;
  reg signed [12:0] MAC_18;
  reg signed [10:0] MAC_19;
  reg signed [9:0] MAC_20;
  wire signed [19:0] sum_0 = $signed(MAC_1) + SCM_0;
  wire signed [19:0] sum_1 = $signed(MAC_2) + SCM_1;
  wire signed [19:0] sum_2 = $signed(MAC_3) + SCM_2;
  wire signed [19:0] sum_3 = $signed(MAC_4) + SCM_3;
  wire signed [19:0] sum_4 = $signed(MAC_5) + SCM_4;
  wire signed [19:0] sum_5 = $signed(MAC_6) + SCM_5;
  wire signed [19:0] sum_6 = $signed(MAC_7) + SCM_6;
  wire signed [19:0] sum_7 = $signed(MAC_8) + SCM_7;
  wire signed [19:0] sum_8 = $signed(MAC_9) + SCM_8;
  wire signed [19:0] sum_9 = $signed(MAC_10) + SCM_9;
  wire signed [19:0] sum_10 = $signed(MAC_11) + SCM_10;
  wire signed [19:0] sum_11 = $signed(MAC_12) + SCM_11;
  wire signed [19:0] sum_12 = $signed(MAC_13) + SCM_12;
  wire signed [19:0] sum_13 = $signed(MAC_14) + SCM_13;
  wire signed [19:0] sum_14 = $signed(MAC_15) + SCM_14;
  wire signed [19:0] sum_15 = $signed(MAC_16) + SCM_15;
  wire signed [19:0] sum_16 = $signed(MAC_17) + SCM_16;
  wire signed [19:0] sum_17 = $signed(MAC_18) + SCM_17;
  wire signed [19:0] sum_18 = $signed(MAC_19) + SCM_18;
  wire signed [19:0] sum_19 = $signed(MAC_20) + SCM_19;
  always @(posedge clk or negedge reset) begin
    if (!reset) begin
      Y <= 20'sd0;
      MAC_0 <= 20'sd0;
      MAC_1 <= 20'sd0;
      MAC_2 <= 20'sd0;
      MAC_3 <= 20'sd0;
      MAC_4 <= 20'sd0;
      MAC_5 <= 20'sd0;
      MAC_6 <= 20'sd0;
      MAC_7 <= 19'sd0;
      MAC_8 <= 19'sd0;
      MAC_9 <= 19'sd0;
      MAC_10 <= 19'sd0;
      MAC_11 <= 18'sd0;
      MAC_12 <= 17'sd0;
      MAC_13 <= 16'sd0;
      MAC_14 <= 16'sd0;
      MAC_15 <= 15'sd0;
      MAC_16 <= 14'sd0;
      MAC_17 <= 14'sd0;
      MAC_18 <= 13'sd0;
      MAC_19 <= 11'sd0;
      MAC_20 <= 10'sd0;
    end else begin
      Y <= MAC_0;
      MAC_20 <= SCM_20[9:0];
      MAC_0 <= sum_0[19:0];
      MAC_1 <= sum_1[19:0];
      MAC_2 <= sum_2[19:0];
      MAC_3 <= sum_3[19:0];
      MAC_4 <= sum_4[19:0];
      MAC_5 <= sum_5[19:0];
      MAC_6 <= sum_6[19:0];
      MAC_7 <= sum_7[18:0];
      MAC_8 <= sum_8[18:0];
      MAC_9 <= sum_9[18:0];
      MAC_10 <= sum_10[18:0];
      MAC_11 <= sum_11[17:0];
      MAC_12 <= sum_12[16:0];
      MAC_13 <= sum_13[15:0];
      MAC_14 <= sum_14[15:0];
      MAC_15 <= sum_15[14:0];
      MAC_16 <= sum_16[13:0];
      MAC_17 <= sum_17[13:0];
      MAC_18 <= sum_18[12:0];
      MAC_19 <= sum_19[10:0];
    end
  end
endmodule
