module rtlpp_06308 #(
  parameter BURST_ENABLE = 1, parameter BURST_COUNT_WIDTH = 3, parameter WORD_SIZE = 4,
  parameter WORD_SIZE_LOG2 = 2, parameter ADDRESS_WIDTH = 32, parameter LENGTH_WIDTH = 32,
  parameter WRITE_FIFO_USED_WIDTH = 5, parameter BURST_WRAPPING_SUPPORT = 1
) (
  input clk, input reset, input sw_reset, input sw_stop, input eop_enabled, input eop, input ready,
  input valid, input early_termination, input write_in, input waitrequest,
  input short_first_access_enable, input short_last_access_enable, input short_first_and_last_access_enable,
  input last_access, input [31:0] length, input [31:0] address_in, input [2:0] max_burst_count,
  input [5:0] write_fifo_used,
  output [31:0] address_out, output write_out, output [2:0] burst_count, output stall,
  output reset_taken, output stopped
);
  reg packet_complete; reg [31:0] addr_r; reg [2:0] bcnt; reg [2:0] bcount_r;
  wire idle = (bcnt == 3'd0);
  wire [29:0] L = length[31:2];
  wire [1:0] offset = address_in[3:2];
  wire burst_of_one = short_first_access_enable | short_last_access_enable |
    short_first_and_last_access_enable | early_termination |
    (idle & (offset != 2'd0)) |
    (~idle & ({2'b00, offset} != ({1'b0, max_burst_count} - 4'd1)));
  wire short_len = (L < {27'd0, max_burst_count}) & ~eop_enabled & ~burst_of_one;
  wire short_pkt = eop_enabled & packet_complete & (write_fifo_used < {3'd0, max_burst_count}) & ~burst_of_one;
  wire short_et = (L < {27'd0, max_burst_count}) & eop_enabled & ~burst_of_one & ~short_pkt;
  wire [2:0] sl_val = {1'b0, length[3:2]};
  wire [2:0] sp_val = {1'b0, write_fifo_used[1:0]};
  wire [2:0] cur_bc = burst_of_one ? 3'd1 : (short_len | short_et) ? sl_val : short_pkt ? sp_val : max_burst_count;
  wire rdy_idle = burst_of_one | (write_fifo_used >= {3'd0, max_burst_count}) |
    ((write_fifo_used >= {3'd0, sl_val}) & (short_len | short_et)) |
    ((write_fifo_used >= {3'd0, sp_val}) & short_pkt);
  wire [33:0] mbc4 = {29'd0, max_burst_count, 2'b00};
  wire rdy_quick = ({2'b00, length} >= mbc4) & ~burst_of_one &
    ((write_fifo_used > {3'd0, max_burst_count}) |
     ((write_fifo_used > {3'd0, sl_val}) & (short_len | short_et)) |
     ((write_fifo_used > {3'd0, sp_val}) & short_pkt));
  wire begin_idle = write_in & idle & rdy_idle;
  wire begin_quick = ~last_access & write_in & (bcnt == 3'd1) & ~waitrequest & rdy_quick;
  wire begin_burst = begin_idle | begin_quick;
  always @(posedge clk or posedge reset) begin
    if (reset) begin packet_complete <= 0; addr_r <= 0; bcnt <= 0; bcount_r <= 0; end
    else begin
      if (packet_complete & (write_fifo_used == 6'd0)) packet_complete <= 1'b0;
      else if (eop & ready & valid) packet_complete <= 1'b1;
      if (begin_burst) begin
        addr_r <= begin_quick ? address_in + 32'd4 : address_in;
        bcount_r <= cur_bc;
      end
      if (begin_burst & ~sw_reset & ~sw_stop) bcnt <= cur_bc;
      else if (bcnt != 3'd0 && !waitrequest) bcnt <= bcnt - 3'd1;
    end
  end
  assign address_out = addr_r; assign burst_count = bcount_r; assign write_out = (bcnt != 3'd0);
  assign stall = (bcnt == 3'd0); assign reset_taken = sw_reset & idle; assign stopped = sw_stop & idle;
endmodule
