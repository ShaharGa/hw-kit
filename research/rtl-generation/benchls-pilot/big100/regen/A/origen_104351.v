module origen_104351 #(
  parameter TEST_IMAGE = 0
) (
  input  wire        clk,
  input  wire        rst,
  output reg  [13:0] data_o
);
  reg [10:0] pix;
  reg [9:0]  lcnt;
  reg        Pixsync;
  reg [7:0]  frame, line, data;
  wire Hsync = (pix < 11'd220);
  wire Vsync = (lcnt < 10'd20);
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      pix <= 11'd0; lcnt <= 10'd0; Pixsync <= 1'b0;
      frame <= 8'd0; line <= 8'd0; data <= 8'd0; data_o <= 14'd0;
    end else begin
      if (pix == 11'd1499) begin
        pix <= 11'd0;
        lcnt <= (lcnt == 10'd499) ? 10'd0 : lcnt + 10'd1;
      end else
        pix <= pix + 11'd1;
      Pixsync <= ~Pixsync;
      if (pix == 11'd0 && lcnt == 10'd0) frame <= frame + 8'd1;
      if (pix == 11'd0) line <= line + 8'd1;
      if (!Hsync && !Vsync) begin
        if (pix[0]) data <= data + 8'd1;
      end else
        data <= {frame[3:0], line[3:0]};
      if (pix[0])
        data_o <= {2'b00, Vsync, Hsync, Pixsync, ~(^data[7:4]), data[7:4], 4'b0000};
      else
        data_o <= {2'b00, Vsync, Hsync, Pixsync, ^data[3:0], 4'b0000, data[3:0]};
    end
  end
endmodule
