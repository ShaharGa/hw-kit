module CDMA_mgc_shift_l #(
  parameter width_a = 4,
  parameter signd_a = 1,
  parameter width_s = 2,
  parameter width_z = 8
) (
  input  [3:0] a,
  input  [1:0] s,
  output [7:0] z
);
  wire [7:0] ax = {{4{a[3]}}, a};
  assign z = ax << s;
endmodule
