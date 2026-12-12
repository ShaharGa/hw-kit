module rtlpp_11441 (
  input clk, input reset_n,
  input [1:0] address, input chipselect, input write_n,
  input [3:0] writedata, input [3:0] in_port,
  output reg irq, output reg [3:0] readdata
);
  reg [3:0] d1, d2, mask, cap;
  wire [3:0] ed = ~d1 & d2;
  wire wr = chipselect & ~write_n;
  reg [3:0] mux;
  always @(*) case (address)
    2'd0: mux = in_port; 2'd1: mux = 4'd0; 2'd2: mux = mask; default: mux = cap;
  endcase
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      d1 <= 4'd0; d2 <= 4'd0; mask <= 4'd0; cap <= 4'd0; irq <= 1'b0; readdata <= 4'd0;
    end else begin
      d1 <= in_port; d2 <= d1;
      if (wr && address == 2'd2) mask <= writedata;
      if (wr && address == 2'd3) cap <= 4'd0; else cap <= cap | ed;
      irq <= |(cap & mask);
      readdata <= mux;
    end
  end
endmodule
