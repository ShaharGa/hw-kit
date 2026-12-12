module autovcoder_081494 #(
  parameter DW = 1,
  parameter AW = 0,
  parameter NUM_WRITE = 0,
  parameter RST_VECTOR = 1'b0
) (
  input CLK,
  input RST,
  input [-1:0] WE,
  input [-1:0] WADDR,
  input [-1:0] WDATA,
  output [0:0] DO
);
  reg r;
  always @(posedge CLK) begin
    if (!RST) r <= RST_VECTOR;
  end
  assign DO = r;
endmodule
