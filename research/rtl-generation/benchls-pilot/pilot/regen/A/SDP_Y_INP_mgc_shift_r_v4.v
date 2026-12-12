module SDP_Y_INP_mgc_shift_r_v4 (
  input [3:0] a,
  input [1:0] s,
  output [7:0] z
);
  wire signed [7:0] ax = {{4{a[3]}}, a};
  assign z = ax >>> s;
endmodule
