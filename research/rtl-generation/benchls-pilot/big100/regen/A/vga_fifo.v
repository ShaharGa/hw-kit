module vga_fifo #(
  parameter aw = 3,
  parameter dw = 8
) (
  input  wire       clk,
  input  wire       aclr,
  input  wire       sclr,
  input  wire       wreq,
  input  wire       rreq,
  input  wire [7:0] d,
  output wire [7:0] q,
  output reg  [3:0] nword,
  output reg        empty,
  output reg        full,
  output wire       aempty,
  output wire       afull
);
  reg [2:0] rp, wp;
  reg [7:0] mem [0:7];
  wire [2:0] rp_n = {rp[1:0], ~(rp[2] ^ rp[1])};
  wire [2:0] wp_n = {wp[1:0], ~(wp[2] ^ wp[1])};
  assign aempty = rreq & ~wreq & (rp_n == wp);
  assign afull = wreq & ~rreq & (wp_n == rp);
  assign q = mem[rp];
  always @(posedge clk) if (wreq) mem[wp] <= d;
  always @(posedge clk or negedge aclr) begin
    if (!aclr) begin
      rp <= 3'd0; wp <= 3'd0; nword <= 4'd0; empty <= 1'b1; full <= 1'b0;
    end else if (sclr) begin
      rp <= 3'd0; wp <= 3'd0; nword <= 4'd0; empty <= 1'b1; full <= 1'b0;
    end else begin
      if (rreq) rp <= rp_n;
      if (wreq) wp <= wp_n;
      empty <= aempty | (empty & (wreq == rreq));
      full <= afull | (full & (wreq == rreq));
      if (wreq && !rreq) nword <= nword + 4'd1;
      else if (rreq && !wreq) nword <= nword - 4'd1;
    end
  end
endmodule
