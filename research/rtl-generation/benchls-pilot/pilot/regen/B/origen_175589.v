module origen_175589 (
  input i_clk,
  input i_rst,
  input i_start_en,
  input [183:0] iic_data_bus,
  input [22:0] iic_done,
  input usb_done,
  output reg o_iic_en,
  output reg usb_en,
  output reg o_led,
  output reg [7:0] usb_data
);
  reg [3:0] i;
  wire [3:0] k = i - 4'd6;
  wire [183:0] sh = iic_data_bus >> {k, 3'b000};

  always @(posedge i_clk or posedge i_rst) begin
    if (i_rst) begin
      i <= 4'd0;
      o_iic_en <= 1'b0;
      usb_en <= 1'b0;
      o_led <= 1'b0;
    end else begin
      case (i)
        4'd0: if (i_start_en) begin o_led <= 1'b1; i <= 4'd1; end
        4'd1: begin o_iic_en <= 1'b1; i <= 4'd2; end
        4'd2: begin o_iic_en <= 1'b0; i <= 4'd5; end
        4'd3: begin usb_en <= 1'b1; i <= 4'd4; end
        4'd4: if (usb_done) begin usb_en <= 1'b0; i <= 4'd5; end
        4'd5: if (iic_done != 23'd0) i <= 4'd6;
        4'd6, 4'd7, 4'd8, 4'd9, 4'd10: begin
          usb_en <= 1'b1;
          i <= (i == 4'd10) ? 4'd0 : i + 4'd1;
        end
        default: ;
      endcase
    end
  end

  // usb_data is not reset
  always @(posedge i_clk) begin
    if (!i_rst && i >= 4'd6 && i <= 4'd10)
      usb_data <= sh[7:0];
  end
endmodule
