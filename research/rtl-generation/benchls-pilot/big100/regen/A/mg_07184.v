module mg_07184 (
  input  wire A,
  input  wire B,
  input  wire C,
  input  wire D,
  input  wire E,
  input  wire F,
  output wire valid
);
  assign valid = ~A & B & D & F & ~(C & E);
endmodule
