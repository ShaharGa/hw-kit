module rtlpp_04903 (
  input clk, input rst,
  input iocs, input iowr, input iord,
  input [2:0] ioaddr,
  input [15:0] din,
  output [15:0] dout,
  input [17:0] rdix, input [17:0] rdiy,
  input riv,
  output pttout, output xmtout,
  output [15:0] x, output [15:0] y,
  output xyv,
  output [15:0] m,
  output [11:0] p,
  output mpv,
  output start, output sync, output dcd,
  output fcd
);
  wire w2 = iocs & iowr & (ioaddr == 3'd2);
  wire w3 = iocs & iowr & (ioaddr == 3'd3);
  wire w7 = iocs & iowr & (ioaddr == 3'd7);
  reg [3:0] dly; reg fm, ptt, xmt; reg [7:0] bsydly; reg [11:0] bsyctr;
  reg [15:0] ix, iy, xi, yi, xo, zo; reg iv0, iv, cv;
  reg [15:0] mag, rssi; reg [11:0] phscor; reg nsdv, rssiv;
  reg [15:0] mem [0:15];
  reg [15:0] magout, frqout, avg, dmux; reg fmov, ftc;
  wire bsy = (bsyctr != 12'd0);
  integer j;
  always @(posedge clk) begin
    if (rst) begin
      dly <= 4'd0; fm <= 1'b0; ptt <= 1'b0; xmt <= 1'b0; bsydly <= 8'd128; bsyctr <= 12'd0;
    end else begin
      if (w2) begin dly <= din[7:4]; fm <= din[0]; end
      if (w7) begin ptt <= din[3]; xmt <= din[0]; end
      if (w3) bsydly <= din[7:0];
      if (nsdv) bsyctr <= {bsydly, 4'hF};
      else if (cv & bsy) bsyctr <= bsyctr - 12'd1;
    end
  end
  always @(posedge clk) begin
    ix <= rdix[15:0]; iy <= rdiy[15:0]; iv0 <= riv;
    if (iv0) begin xi <= ix; yi <= iy; iv <= 1'b1; end
    else if (iv) begin xo <= xi - yi; zo <= 16'd0; cv <= 1'b1; end
    else begin iv <= 1'b0; cv <= 1'b0; end
    if (cv) begin
      mem[0] <= zo;
      for (j = 1; j < 16; j = j + 1) mem[j] <= mem[j-1];
      magout <= xo;
      frqout <= zo - (fm ? mem[dly] : 16'd0);
    end
    fmov <= cv;
    if (fmov) begin avg <= frqout; ftc <= (frqout > magout); end
    case ({ioaddr[2], ioaddr[0]})
      2'b00: dmux <= rssi;
      2'b01: dmux <= {2'b00, nsdv, ftc, phscor};
      2'b10: dmux <= avg;
      default: dmux <= {2'b00, nsdv, ftc, bsy, 11'd0};
    endcase
  end
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      mag <= 16'd0; rssi <= 16'd0; phscor <= 12'd0; nsdv <= 1'b0; rssiv <= 1'b0;
    end else if (cv) begin
      mag <= xo; rssi <= {1'b0, mag[15:1]}; phscor <= zo[11:0]; nsdv <= 1'b1; rssiv <= 1'b1;
    end else begin
      nsdv <= 1'b0; rssiv <= 1'b0;
    end
  end
  assign dout = dmux; assign pttout = ptt; assign xmtout = xmt;
  assign x = magout; assign y = frqout; assign xyv = fmov;
  assign m = rssi; assign p = phscor; assign mpv = rssiv;
  assign start = nsdv; assign sync = nsdv; assign dcd = nsdv; assign fcd = ftc;
endmodule
