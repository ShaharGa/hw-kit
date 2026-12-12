module rtlpp_06275 #(
  parameter BURST_ENABLE = 1,
  parameter BURST_COUNT_WIDTH = 3,
  parameter WORD_SIZE = 4,
  parameter WORD_SIZE_LOG2 = 2,
  parameter ADDRESS_WIDTH = 32,
  parameter LENGTH_WIDTH = 32,
  parameter WRITE_FIFO_USED_WIDTH = 5,
  parameter BURST_WRAPPING_SUPPORT = 1
) (
  input clk,
  input reset,
  input sw_reset,
  input sw_stop,
  input [31:0] length,
  input eop_enabled,
  input eop,
  input ready,
  input valid,
  input early_termination,
  input [31:0] address_in,
  input write_in,
  input [2:0] max_burst_count,
  input [5:0] write_fifo_used,
  input waitrequest,
  input short_first_access_enable,
  input short_last_access_enable,
  input short_first_and_last_access_enable,
  output [31:0] address_out,
  output write_out,
  output stall,
  output reset_taken,
  output stopped,
  output [2:0] burst_count
);
  reg pc;
  reg [31:0] addr;
  reg [2:0] bc, bcd;
  wire [2:0] mbc = max_burst_count;
  wire [5:0] wfu = write_fifo_used;
  wire idle = (bc == 3'd0);
  wire dec = ~idle & ~waitrequest;
  wire [1:0] off = address_in[3:2];
  wire [3:0] offp1 = {2'b00, off} + 4'd1;
  wire b1 = short_first_access_enable | short_last_access_enable | short_first_and_last_access_enable |
            early_termination | (idle & (off != 2'd0)) | (~idle & (offp1 != {1'b0, mbc}));
  wire [29:0] L = length[31:2];
  wire [1:0] sl = L[1:0];
  wire [1:0] sp = wfu[1:0];
  wire Llt = (L < {27'd0, mbc});
  wire sle = Llt & ~eop_enabled & ~b1;
  wire sete = Llt & eop_enabled & ~b1;
  wire spe = ~sete & eop_enabled & pc & (wfu < {3'd0, mbc}) & ~b1;
  wire rdy_idle = b1 | ((wfu >= {4'd0, sl}) & sle) | ((wfu >= {4'd0, sl}) & sete) |
                  ((wfu >= {4'd0, sp}) & spe) | (wfu >= {3'd0, mbc});
  wire rdy_q = ({2'b00, length} >= {29'd0, mbc, 2'b00}) & ~b1 &
               (((wfu > {4'd0, sl}) & sle) | ((wfu > {4'd0, sl}) & sete) |
                ((wfu > {4'd0, sp}) & spe) | (wfu > {3'd0, mbc}));
  wire bbi = write_in & idle & rdy_idle;
  wire bbq = write_in & (bc == 3'd1) & ~waitrequest & rdy_q;
  wire bb = bbq | bbi;
  reg [2:0] ibc;
  always @(*) begin
    case ({spe, sete, sle, b1})
      4'b0001: ibc = 3'd1;
      4'b0010: ibc = {1'b0, sl};
      4'b0100: ibc = {1'b0, sl};
      4'b1000: ibc = {1'b0, sp};
      default: ibc = mbc;
    endcase
  end

  always @(posedge clk or posedge reset) begin
    if (reset) begin
      pc <= 1'b0; addr <= 32'd0; bc <= 3'd0; bcd <= 3'd0;
    end else begin
      if (pc & (wfu == 6'd0)) pc <= 1'b0;
      else if (eop & ready & valid) pc <= 1'b1;
      if (bb) begin
        addr <= bbq ? (address_in + 32'd4) : address_in;
        bcd <= ibc;
      end
      if (bb & ~sw_reset & ~sw_stop) bc <= ibc;
      else if (dec) bc <= bc - 3'd1;
    end
  end

  assign address_out = addr;
  assign burst_count = bcd;
  assign write_out = ~idle;
  assign stall = idle;
  assign reset_taken = sw_reset & idle;
  assign stopped = sw_stop & idle;
endmodule
