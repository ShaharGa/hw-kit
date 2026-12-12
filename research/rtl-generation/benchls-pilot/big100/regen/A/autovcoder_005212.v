module autovcoder_005212 #(
  parameter DWIDTH_RATIO = 2, parameter TCL_BUS_WIDTH = 4, parameter CAS_WR_LAT_BUS_WIDTH = 4
) (
  input ctl_clk, input ctl_reset_n, input [3:0] mem_tcl, input [3:0] mem_cas_wr_lat,
  input do_write, input do_read, output int_odt_l, output int_odt_h
);
  reg [3:0] diff; reg do_read_r; reg [2:0] wcnt, rcnt; reg odt;
  wire rd_req = (diff > 4'd1) ? do_read_r : do_read;
  always @(posedge ctl_clk or negedge ctl_reset_n) begin
    if (!ctl_reset_n) begin diff <= 0; do_read_r <= 0; wcnt <= 0; rcnt <= 0; odt <= 0; end
    else begin
      diff <= mem_tcl - mem_cas_wr_lat;
      do_read_r <= do_read;
      if (do_write) wcnt <= 3'd1; else if (wcnt == 3'd4) wcnt <= 3'd0; else if (wcnt != 3'd0) wcnt <= wcnt + 3'd1;
      if (rd_req) rcnt <= 3'd1; else if (rcnt == 3'd4) rcnt <= 3'd0; else if (rcnt != 3'd0) rcnt <= rcnt + 3'd1;
      odt <= do_write | rd_req | (wcnt != 3'd0) | (rcnt != 3'd0);
    end
  end
  assign int_odt_l = odt; assign int_odt_h = odt;
endmodule
