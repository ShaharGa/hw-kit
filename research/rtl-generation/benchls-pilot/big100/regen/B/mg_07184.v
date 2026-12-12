module mg_07184 (
  input  A, B, C, D, E, F,
  output valid
);
  assign valid = ~A & B & ~C & D & ~E & F;
endmodule
