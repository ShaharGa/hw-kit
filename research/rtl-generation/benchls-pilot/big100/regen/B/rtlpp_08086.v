module rtlpp_08086 (
  input clk,
  input reset_n,
  input [1:0] address,
  input chipselect,
  input write_n,
  input [31:0] writedata,
  input [2:0] in_port,
  output irq,
  output reg [31:0] readdata
);
  reg [2:0] irq_mask, d1, d2, edge_capture;
  wire wr = chipselect & ~write_n;
  reg [2:0] rm;
  always @(*) begin
    case (address)
      2'b00: rm = in_port;
      2'b10: rm = irq_mask;
      2'b11: rm = edge_capture;
      default: rm = 3'd0;
    endcase
  end
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      readdata <= 32'd0; irq_mask <= 3'd0; d1 <= 3'd0; d2 <= 3'd0; edge_capture <= 3'd0;
    end else begin
      readdata <= {29'd0, rm};
      if (wr && address == 2'b10) irq_mask <= writedata[2:0];
      d1 <= in_port;
      d2 <= d1;
      if (wr && address == 2'b11) edge_capture <= 3'd0;
      else edge_capture <= edge_capture | (d1 & ~d2);
    end
  end
  assign irq = |(edge_capture & irq_mask);
endmodule
