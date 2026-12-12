module vga_fifo #(
  parameter aw = 3,
  parameter dw = 8
) (
  input            clk,
  input            aclr,
  input            sclr,
  input            wreq,
  input            rreq,
  input      [7:0] d,
  output     [7:0] q,
  output reg [3:0] nword,
  output reg       empty,
  output reg       full,
  output           aempty,
  output           afull
);
  reg [7:0] mem [0:7];
  reg [2:0] rp, wp;
  wire [2:0] nrp = {rp[1:0], 1'b1 ^ rp[2] ^ rp[1]};
  wire [2:0] nwp = {wp[1:0], 1'b1 ^ wp[2] ^ wp[1]};
  assign q = mem[rp];
  assign aempty = (nrp == wp) & rreq & ~wreq;
  assign afull  = (nwp == rp) & wreq & ~rreq;

  always @(posedge clk)
    if (wreq) mem[wp] <= d;

  always @(posedge clk or negedge aclr) begin
    if (!aclr) begin
      rp <= 3'd0; wp <= 3'd0; empty <= 1'b1; full <= 1'b0; nword <= 4'd0;
    end else if (sclr) begin
      rp <= 3'd0; wp <= 3'd0; empty <= 1'b1; full <= 1'b0; nword <= 4'd0;
    end else begin
      if (rreq) rp <= nrp;
      if (wreq) wp <= nwp;
      empty <= aempty | (empty & (~wreq ^ rreq));
      full  <= afull | (full & (~rreq ^ wreq));
      if (wreq & ~rreq) nword <= nword + 4'd1;
      else if (rreq & ~wreq) nword <= nword - 4'd1;
    end
  end
endmodule
