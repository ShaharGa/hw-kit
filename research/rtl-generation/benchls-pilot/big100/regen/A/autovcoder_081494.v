module autovcoder_081494(CLK, RST, WE, WADDR, WDATA, DO);
parameter DW = 1;
parameter AW = 0;
parameter RST_VECTOR = 1'b0;
parameter NUM_WRITE = 0;
input CLK;
input RST;
input [NUM_WRITE-1:0] WE;
input [NUM_WRITE-1:0] WADDR;
input [NUM_WRITE-1:0] WDATA;
output reg DO;
always @(posedge CLK) begin
  if (!RST) DO <= RST_VECTOR;
end
endmodule
