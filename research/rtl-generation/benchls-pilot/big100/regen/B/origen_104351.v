module origen_104351 #(
  parameter TEST_IMAGE = 0
) (
  input             clk,
  input             rst,
  output reg [13:0] data_o
);
  reg [10:0] cp;
  reg [9:0]  cl;
  reg        pix;
  reg [7:0]  fr, ln, d;
  wire H = (cp < 11'd220);
  wire V = (cl < 10'd20);

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      cp <= 11'd0; cl <= 10'd0; pix <= 1'b0; fr <= 8'd0; ln <= 8'd0; d <= 8'd0; data_o <= 14'd0;
    end else begin
      cp <= (cp == 11'd1499) ? 11'd0 : cp + 11'd1;
      if (cp == 11'd1499) cl <= (cl == 10'd499) ? 10'd0 : cl + 10'd1;
      pix <= ~pix;
      if (cp == 11'd0 && cl == 10'd0) fr <= fr + 8'd1;
      if (cp == 11'd0) ln <= ln + 8'd1;
      if (!H && !V) d <= cp[0] ? d + 8'd1 : d;
      else d <= {fr[3:0], ln[3:0]};
      data_o <= {2'b00, V, H, pix, (cp[0] ? ~(^d[7:4]) : (^d[3:0])), (cp[0] ? {d[7:4], 4'b0} : {4'b0, d[3:0]})};
    end
  end
endmodule
