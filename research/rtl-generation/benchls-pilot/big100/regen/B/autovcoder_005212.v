module autovcoder_005212 #(
  parameter DWIDTH_RATIO = 2,
  parameter TCL_BUS_WIDTH = 4,
  parameter CAS_WR_LAT_BUS_WIDTH = 4
) (
  input ctl_clk, input ctl_reset_n,
  input [3:0] mem_tcl, input [3:0] mem_cas_wr_lat,
  input do_write, input do_read,
  output int_odt_l, output int_odt_h
);
  reg [3:0] diff; reg do_read_r; reg [2:0] wc, rc; reg odt;
  wire rd = (diff > 4'd1) ? do_read_r : do_read;
  always @(posedge ctl_clk or negedge ctl_reset_n) begin
    if (!ctl_reset_n) begin
      diff <= 4'd0; do_read_r <= 1'b0; wc <= 3'd0; rc <= 3'd0; odt <= 1'b0;
    end else begin
      diff <= mem_tcl - mem_cas_wr_lat;
      do_read_r <= do_read;
      if (do_write) wc <= 3'd1; else if (wc == 3'd4) wc <= 3'd0; else if (wc > 3'd0) wc <= wc + 3'd1; else wc <= 3'd0;
      if (rd) rc <= 3'd1; else if (rc == 3'd4) rc <= 3'd0; else if (rc > 3'd0) rc <= rc + 3'd1; else rc <= 3'd0;
      odt <= do_write | rd | (wc != 3'd0) | (rc != 3'd0);
    end
  end
  assign int_odt_l = odt; assign int_odt_h = odt;
endmodule
