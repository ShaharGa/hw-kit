module rtlpp_04903 (
  input iocs, input iowr, input iord, input riv, input clk, input rst,
  input [2:0] ioaddr, input [15:0] din, input [17:0] rdix, input [17:0] rdiy,
  output reg [15:0] dout, output [15:0] x, output [15:0] y, output [15:0] m, output [11:0] p,
  output pttout, output xyv, output mpv, output start, output sync, output dcd, output fcd, output xmtout
);
  wire wr = iocs & iowr;
  reg [3:0] dly; reg fm, ptt, xmt; reg [7:0] bsydly;
  always @(posedge clk) begin
    if (rst) begin dly <= 4'd0; fm <= 1'b0; ptt <= 1'b0; xmt <= 1'b0; bsydly <= 8'd128; end
    else begin
      if (wr && ioaddr == 3'd2) begin dly <= din[7:4]; fm <= din[0]; end
      if (wr && ioaddr == 3'd7) begin ptt <= din[3]; xmt <= din[0]; end
      if (wr && ioaddr == 3'd3) bsydly <= din[7:0];
    end
  end
  assign pttout = ptt; assign xmtout = xmt;

  reg [17:0] rdix0, rdiy0; reg riv0;
  reg [15:0] xi, yi, xo, zo; reg iv, ov;
  always @(posedge clk) begin
    rdix0 <= rdix; rdiy0 <= rdiy; riv0 <= riv;
    if (riv0) begin xi <= rdix0[15:0]; yi <= rdiy0[15:0]; iv <= 1'b1; end
    else if (iv) begin xo <= xi - yi; zo <= 16'd0; ov <= 1'b1; end
    else begin iv <= 1'b0; ov <= 1'b0; end
  end
  wire cv = ov;

  reg [15:0] mag, rssi; reg [11:0] phscor; reg nv, rv;
  always @(posedge clk or posedge rst) begin
    if (rst) begin mag <= 0; rssi <= 0; phscor <= 0; nv <= 0; rv <= 0; end
    else if (cv) begin mag <= xo; rssi <= {1'b0, mag[15:1]}; phscor <= zo[11:0]; nv <= 1'b1; rv <= 1'b1; end
    else begin nv <= 1'b0; rv <= 1'b0; end
  end
  assign start = nv; assign sync = nv; assign dcd = nv; assign mpv = rv;
  assign m = rssi; assign p = phscor;

  reg [11:0] bsyctr;
  always @(posedge clk) begin
    if (rst) bsyctr <= 12'd0;
    else if (dcd) bsyctr <= {bsydly, 4'b1111};
    else if (cv && bsyctr != 12'd0) bsyctr <= bsyctr - 12'd1;
  end
  wire bsy = (bsyctr != 12'd0);

  reg [15:0] dl [0:15];
  integer i;
  always @(posedge clk) if (cv) begin
    dl[0] <= zo;
    for (i = 1; i < 16; i = i + 1) dl[i] <= dl[i-1];
  end
  wire [15:0] dlyphs = dl[dly];
  reg [15:0] magout, frqout, avg; reg fmov, ftc;
  always @(posedge clk) begin
    if (cv) begin magout <= xo; frqout <= fm ? (zo - dlyphs) : zo; end
    fmov <= cv;
    if (fmov) begin avg <= frqout; ftc <= (frqout > magout); end
  end
  assign x = magout; assign y = frqout; assign xyv = fmov; assign fcd = ftc;

  always @(posedge clk) begin
    case ({ioaddr[2], ioaddr[0]})
      2'b00: dout <= rssi;
      2'b01: dout <= {2'b00, dcd, ftc, phscor};
      2'b10: dout <= avg;
      2'b11: dout <= {2'b00, dcd, ftc, bsy, 11'd0};
    endcase
  end
endmodule
