module rtlpp_08086(address, chipselect, clk, in_port, reset_n, write_n, writedata, irq, readdata);
input [1:0] address;
input chipselect;
input clk;
input [2:0] in_port;
input reset_n;
input write_n;
input [31:0] writedata;
output irq;
output reg [31:0] readdata;
reg [2:0] d1, d2, irq_mask, edge_capture;
wire [2:0] edge_detect = d1 & ~d2;
reg [2:0] read_mux;
always @(*) begin
  case (address)
    2'd0: read_mux = in_port;
    2'd2: read_mux = irq_mask;
    2'd3: read_mux = edge_capture;
    default: read_mux = 3'd0;
  endcase
end
integer i;
always @(posedge clk or negedge reset_n) begin
  if (!reset_n) begin
    d1 <= 3'd0; d2 <= 3'd0; irq_mask <= 3'd0; edge_capture <= 3'd0; readdata <= 32'd0;
  end else begin
    d1 <= in_port;
    d2 <= d1;
    readdata <= {29'd0, read_mux};
    if (chipselect && !write_n && address == 2'd2) irq_mask <= writedata[2:0];
    if (chipselect && !write_n && address == 2'd3) edge_capture <= 3'd0;
    else edge_capture <= edge_capture | edge_detect;
  end
end
assign irq = |(edge_capture & irq_mask);
endmodule
