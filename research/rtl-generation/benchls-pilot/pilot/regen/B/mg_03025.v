module mg_03025 (
  input [19:0] i_data,
  output [26:0] o_data_36,
  output [26:0] o_data_83
);
  wire [26:0] x = {{7{i_data[19]}}, i_data};
  assign o_data_36 = x * 27'd36;
  assign o_data_83 = x * 27'd83;
endmodule
