module rtlpp_11441 (
  input [1:0] address, input chipselect, input clk, input [3:0] in_port, input reset_n,
  input write_n, input [3:0] writedata, output reg irq, output reg [3:0] readdata
);
  reg [3:0] d1, d2, irq_mask, edge_capture;
  wire [3:0] edge_detect = ~d1 & d2;
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin d1 <= 0; d2 <= 0; irq_mask <= 0; edge_capture <= 0; readdata <= 0; irq <= 0; end
    else begin
      d1 <= in_port; d2 <= d1;
      if (chipselect && !write_n && address == 2'd2) irq_mask <= writedata;
      if (chipselect && !write_n && address == 2'd3) edge_capture <= 4'd0;
      else edge_capture <= edge_capture | edge_detect;
      case (address)
        2'd0: readdata <= in_port;
        2'd1: readdata <= 4'd0;
        2'd2: readdata <= irq_mask;
        2'd3: readdata <= edge_capture;
      endcase
      irq <= |(edge_capture & irq_mask);
    end
  end
endmodule
