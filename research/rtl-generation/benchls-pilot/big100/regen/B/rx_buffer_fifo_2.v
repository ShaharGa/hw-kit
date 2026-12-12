module rx_buffer_fifo_2 #(
  parameter WIDTH = 400
) (
  input              clk,
  input              arst,
  input      [399:0] din,
  input              din_valid,
  input              dout_wait,
  output reg [399:0] dout,
  output             dout_valid,
  output reg         overflow
);
  reg [399:0] sa, sb;
  reg [1:0] wp, rp;
  reg cv;
  wire full = (wp[1] ^ rp[1]) & (wp[0] == rp[0]);
  wire empty = (wp == rp);
  wire rn = (~empty & (~cv | ~dout_wait)) | (din_valid & full);
  assign dout_valid = cv & ~dout_wait;

  always @(posedge clk or posedge arst) begin
    if (arst) begin
      sa <= 400'd0; sb <= 400'd0; wp <= 2'd0; rp <= 2'd0; cv <= 1'b0; dout <= 400'd0; overflow <= 1'b0;
    end else begin
      if (din_valid) begin
        wp <= wp + 2'd1;
        if (wp[0] == 1'b0) sa <= din; else sb <= din;
      end
      cv <= rn ? 1'b1 : (cv & dout_wait);
      if (rn) begin
        dout <= rp[0] ? sb : sa;
        rp <= rp + 2'd1;
      end
      overflow <= din_valid & full & cv & dout_wait;
    end
  end
endmodule
