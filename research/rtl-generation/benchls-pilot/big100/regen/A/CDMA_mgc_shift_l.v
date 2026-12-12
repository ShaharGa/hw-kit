module CDMA_mgc_shift_l #(
  parameter width_a = 4,
  parameter signd_a = 1,
  parameter width_s = 2,
  parameter width_z = 8
) (
  input  wire [3:0] a,
  input  wire [1:0] s,
  output wire [7:0] z
);
  wire [7:0] ext = {{4{a[3]}}, a};
  assign z = ext << s;
endmodule
