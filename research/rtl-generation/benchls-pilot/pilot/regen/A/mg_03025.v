module mg_03025 (
  input signed [19:0] i_data,
  output signed [26:0] o_data_36,
  output signed [26:0] o_data_83
);
  wire signed [26:0] x = i_data;
  assign o_data_36 = x * 27'sd36;
  assign o_data_83 = x * 27'sd83;
endmodule
