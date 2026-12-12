module rtlpp_11061 (
  input [3:0] address, input begintransfer, input clk, input reset_n, input write,
  input [31:0] writedata, output reg [31:0] readdata
);
  reg [63:0] tc0, tc1, tc2, tc3, ec0, ec1, ec2, ec3;
  reg en0, en1, en2, en3;
  wire ws = write & begintransfer;
  wire stop0 = ws & (address == 4'd0), go0 = ws & (address == 4'd1);
  wire stop1 = ws & (address == 4'd4), go1 = ws & (address == 4'd5);
  wire stop2 = ws & (address == 4'd8), go2 = ws & (address == 4'd9);
  wire stop3 = ws & (address == 4'd12), go3 = ws & (address == 4'd13);
  wire grst = stop0 & writedata[0];
  wire gen = en0 | go0;
  always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
      tc0<=0; tc1<=0; tc2<=0; tc3<=0; ec0<=0; ec1<=0; ec2<=0; ec3<=0;
      en0<=0; en1<=0; en2<=0; en3<=0; readdata<=0;
    end else begin
      if (stop0 | grst) en0 <= 1'b0; else if (go0) en0 <= 1'b1;
      if (stop1 | grst) en1 <= 1'b0; else if (go1) en1 <= 1'b1;
      if (stop2 | grst) en2 <= 1'b0; else if (go2) en2 <= 1'b1;
      if (stop3 | grst) en3 <= 1'b0; else if (go3) en3 <= 1'b1;
      if (grst) tc0 <= 0; else if (en0 & gen) tc0 <= tc0 + 64'd1;
      if (grst) tc1 <= 0; else if (en1 & gen) tc1 <= tc1 + 64'd1;
      if (grst) tc2 <= 0; else if (en2 & gen) tc2 <= tc2 + 64'd1;
      if (grst) tc3 <= 0; else if (en3 & gen) tc3 <= tc3 + 64'd1;
      if (grst) ec0 <= 0; else if (go0 & gen) ec0 <= ec0 + 64'd1;
      if (grst) ec1 <= 0; else if (go1 & gen) ec1 <= ec1 + 64'd1;
      if (grst) ec2 <= 0; else if (go2 & gen) ec2 <= ec2 + 64'd1;
      if (grst) ec3 <= 0; else if (go3 & gen) ec3 <= ec3 + 64'd1;
      case (address)
        4'd0: readdata <= tc0[31:0];  4'd1: readdata <= tc0[63:32]; 4'd2: readdata <= ec0[31:0];
        4'd4: readdata <= tc1[31:0];  4'd5: readdata <= tc1[63:32]; 4'd6: readdata <= ec1[31:0];
        4'd8: readdata <= tc2[31:0];  4'd9: readdata <= tc2[63:32]; 4'd10: readdata <= ec2[31:0];
        4'd12: readdata <= tc3[31:0]; 4'd13: readdata <= tc3[63:32]; 4'd14: readdata <= ec3[31:0];
        default: readdata <= 32'd0;
      endcase
    end
  end
endmodule
