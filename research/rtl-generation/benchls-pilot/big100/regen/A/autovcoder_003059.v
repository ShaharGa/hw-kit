module autovcoder_003059(reset, dataclk, main_state, channel, ADC_DOUT, ADC_CS, ADC_SCLK, ADC_register);
parameter ms_wait = 99;
parameter ms_clk1_a = 100;
parameter ms_clk11_a = 140;
input reset;
input dataclk;
input [31:0] main_state;
input [5:0] channel;
input ADC_DOUT;
output reg ADC_CS;
output reg ADC_SCLK;
output reg [15:0] ADC_register;
always @(posedge dataclk) begin
  if (reset) begin
    ADC_CS <= 1'b1;
    ADC_SCLK <= 1'b1;
  end else if (main_state == ms_wait) begin
    ADC_CS <= 1'b1;
    ADC_SCLK <= 1'b1;
  end else if (main_state == ms_clk1_a) begin
    if (channel == 6'd0) begin
      ADC_CS <= 1'b0; ADC_SCLK <= 1'b1;
    end else if (channel <= 6'd24) begin
      ADC_CS <= 1'b0; ADC_SCLK <= 1'b0;
    end else begin
      ADC_CS <= 1'b1; ADC_SCLK <= 1'b1;
    end
  end else if (main_state == ms_clk11_a) begin
    ADC_SCLK <= 1'b1;
    if (channel >= 6'd4 && channel <= 6'd19)
      ADC_register[5'd19 - channel[4:0]] <= ADC_DOUT;
  end
end
endmodule
