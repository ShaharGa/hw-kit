module origen_175589 (
  input i_clk,
  input i_rst,
  input i_start_en,
  input usb_done,
  input [183:0] iic_data_bus,
  input [22:0] iic_done,
  output reg o_iic_en,
  output reg usb_en,
  output reg o_led,
  output reg [7:0] usb_data
);
  reg [3:0] state;
  always @(posedge i_clk or posedge i_rst) begin
    if (i_rst) begin
      state <= 4'd0;
      o_iic_en <= 1'b0;
      usb_en <= 1'b0;
      o_led <= 1'b0;
    end else begin
      case (state)
        4'd0: if (i_start_en) begin o_led <= 1'b1; state <= 4'd1; end
        4'd1: begin o_iic_en <= 1'b1; state <= 4'd2; end
        4'd2: begin o_iic_en <= 1'b0; state <= 4'd5; end
        4'd3: begin usb_en <= 1'b1; state <= 4'd4; end
        4'd4: if (usb_done) begin usb_en <= 1'b0; state <= 4'd5; end
        4'd5: if (|iic_done) state <= 4'd6;
        4'd6: begin usb_data <= iic_data_bus[7:0];   usb_en <= 1'b1; state <= 4'd7; end
        4'd7: begin usb_data <= iic_data_bus[15:8];  usb_en <= 1'b1; state <= 4'd8; end
        4'd8: begin usb_data <= iic_data_bus[23:16]; usb_en <= 1'b1; state <= 4'd9; end
        4'd9: begin usb_data <= iic_data_bus[31:24]; usb_en <= 1'b1; state <= 4'd10; end
        4'd10: begin usb_data <= iic_data_bus[39:32]; usb_en <= 1'b1; state <= 4'd0; end
        default: ;
      endcase
    end
  end
endmodule
