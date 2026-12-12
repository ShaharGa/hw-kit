module rtlpp_06275(clk, reset, sw_reset, sw_stop, length, eop_enabled, eop, ready, valid, early_termination,
  address_in, write_in, max_burst_count, write_fifo_used, waitrequest, short_first_access_enable,
  short_last_access_enable, short_first_and_last_access_enable,
  address_out, write_out, burst_count, stall, reset_taken, stopped);
parameter BURST_ENABLE = 1;
parameter BURST_COUNT_WIDTH = 3;
parameter WORD_SIZE = 4;
parameter WORD_SIZE_LOG2 = 2;
parameter ADDRESS_WIDTH = 32;
parameter LENGTH_WIDTH = 32;
parameter WRITE_FIFO_USED_WIDTH = 5;
parameter BURST_WRAPPING_SUPPORT = 1;
input clk, reset, sw_reset, sw_stop;
input [31:0] length;
input eop_enabled, eop, ready, valid, early_termination;
input [31:0] address_in;
input write_in;
input [2:0] max_burst_count;
input [5:0] write_fifo_used;
input waitrequest, short_first_access_enable, short_last_access_enable, short_first_and_last_access_enable;
output [31:0] address_out;
output write_out;
output [2:0] burst_count;
output stall, reset_taken, stopped;

reg packet_complete;
reg [31:0] address_d1;
reg [2:0] burst_counter;
reg [2:0] count_d1;

wire idle = (burst_counter == 3'd0);
wire [31:0] words = length >> 2;
wire [1:0] offset = address_in[3:2];
wire [31:0] mbc32 = {29'd0, max_burst_count};
wire [31:0] mbcm1 = mbc32 - 32'd1;
wire one_en = short_first_access_enable | short_last_access_enable | short_first_and_last_access_enable |
              early_termination | (idle & (offset != 2'd0)) | (~idle & ({30'd0, offset} != mbcm1));
wire wlt = (words < mbc32);
wire slen_en = wlt & ~eop_enabled & ~one_en;
wire sterm_en = wlt & eop_enabled & ~one_en;
wire spkt_en = ~sterm_en & eop_enabled & packet_complete & ({26'd0, write_fifo_used} < mbc32) & ~one_en;
wire [2:0] slen = {1'b0, length[3:2]};
wire [2:0] spkt = {1'b0, write_fifo_used[1:0]};
wire [5:0] wfu = write_fifo_used;
wire ready_idle = one_en | ((wfu >= {3'd0, slen}) & (slen_en | sterm_en)) | ((wfu >= {3'd0, spkt}) & spkt_en) |
                  (wfu >= {3'd0, max_burst_count});
wire ready_quick = ({1'b0, length} >= {30'd0, max_burst_count, 2'b00}) & ~one_en &
                   ( ((wfu > {3'd0, slen}) & (slen_en | sterm_en)) | ((wfu > {3'd0, spkt}) & spkt_en) |
                     (wfu > {3'd0, max_burst_count}) );
wire begin_idle = write_in & idle & ready_idle;
wire begin_quick = write_in & (burst_counter == 3'd1) & ~waitrequest & ready_quick;
wire begin_x = begin_idle | begin_quick;
reg [2:0] ibc;
always @(*) begin
  case ({spkt_en, sterm_en, slen_en, one_en})
    4'b0001: ibc = 3'd1;
    4'b0010: ibc = slen;
    4'b0100: ibc = slen;
    4'b1000: ibc = spkt;
    default: ibc = max_burst_count;
  endcase
end
always @(posedge clk or posedge reset) begin
  if (reset) begin
    packet_complete <= 1'b0;
    address_d1 <= 32'd0;
    burst_counter <= 3'd0;
    count_d1 <= 3'd0;
  end else begin
    if (packet_complete && write_fifo_used == 6'd0) packet_complete <= 1'b0;
    else if (eop & ready & valid) packet_complete <= 1'b1;
    if (begin_x) address_d1 <= begin_quick ? (address_in + 32'd4) : address_in;
    if (begin_x & ~sw_reset & ~sw_stop) burst_counter <= ibc;
    else if (burst_counter != 3'd0 && !waitrequest) burst_counter <= burst_counter - 3'd1;
    if (begin_x) count_d1 <= ibc;
  end
end
assign address_out = address_d1;
assign burst_count = count_d1;
assign write_out = ~idle;
assign stall = idle;
assign reset_taken = sw_reset & idle;
assign stopped = sw_stop & idle;
endmodule
