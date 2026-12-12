module rx_buffer_fifo_2 #(
  parameter WIDTH = 400
) (
  input  wire             clk,
  input  wire             arst,
  input  wire [WIDTH-1:0] din,
  input  wire             din_valid,
  output reg  [WIDTH-1:0] dout,
  input  wire             dout_wait,
  output wire             dout_valid,
  output reg              overflow
);
  reg [WIDTH-1:0] slotA, slotB;
  reg [1:0] wp, rp;
  reg content_valid;
  wire full = (wp[1] != rp[1]) && (wp[0] == rp[0]);
  wire empty = (wp == rp);
  wire rd = (!empty && (!content_valid || !dout_wait)) || (din_valid && full);
  always @(posedge clk or posedge arst) begin
    if (arst) begin
      slotA <= {WIDTH{1'b0}}; slotB <= {WIDTH{1'b0}};
      wp <= 2'd0; rp <= 2'd0; dout <= {WIDTH{1'b0}};
      content_valid <= 1'b0; overflow <= 1'b0;
    end else begin
      if (din_valid) begin
        if (!wp[0]) slotA <= din; else slotB <= din;
        wp <= wp + 2'd1;
      end
      content_valid <= content_valid & dout_wait;
      if (rd) begin
        content_valid <= 1'b1;
        dout <= rp[0] ? slotB : slotA;
        rp <= rp + 2'd1;
      end
      overflow <= din_valid & full & content_valid & dout_wait;
    end
  end
  assign dout_valid = content_valid & ~dout_wait;
endmodule
