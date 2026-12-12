module rtlpp_10942 #(
    parameter BURST_ENABLE = 1,
    parameter BURST_COUNT_WIDTH = 3,
    parameter WORD_SIZE = 4,
    parameter WORD_SIZE_LOG2 = 2,
    parameter ADDRESS_WIDTH = 32,
    parameter LENGTH_WIDTH = 32,
    parameter WRITE_FIFO_USED_WIDTH = 5,
    parameter BURST_WRAPPING_SUPPORT = 1
)(
    input  wire clk,
    input  wire reset,
    input  wire sw_reset,
    input  wire sw_stop,
    input  wire [LENGTH_WIDTH-1:0] length,
    input  wire eop_enabled,
    input  wire eop,
    input  wire ready,
    input  wire valid,
    input  wire early_termination,
    input  wire [ADDRESS_WIDTH-1:0] address_in,
    input  wire write_in,
    input  wire [BURST_COUNT_WIDTH-1:0] max_burst_count,
    input  wire [WRITE_FIFO_USED_WIDTH:0] write_fifo_used,
    input  wire waitrequest,
    input  wire short_first_access_enable,
    input  wire short_last_access_enable,
    input  wire short_first_and_last_access_enable,
    output wire [ADDRESS_WIDTH-1:0] address_out,
    output wire write_out,
    output wire [BURST_COUNT_WIDTH-1:0] burst_count,
    output wire stall,
    output wire reset_taken,
    output wire stopped
);
    reg pc;
    reg [31:0] ad;
    reg [2:0] bc;
    reg [2:0] ibd;

    wire idle = (bc == 3'd0);
    wire [31:0] L = {2'b00, length[31:2]};
    wire [1:0] off = address_in[3:2];
    wire [2:0] mbc = max_burst_count;
    wire [5:0] wfu = write_fifo_used;
    wire off_last = ({2'b00, off} + 4'd1) == {1'b0, mbc};

    wire b1 = short_first_access_enable | short_last_access_enable |
              short_first_and_last_access_enable | early_termination |
              (idle & (off != 2'd0)) | (~idle & ~off_last);
    wire lt = (L < {29'd0, mbc});
    wire sle = lt & ~eop_enabled & ~b1;
    wire see = lt & eop_enabled & ~b1;
    wire spe = ~see & eop_enabled & pc & (wfu < {3'd0, mbc}) & ~b1;
    wire [2:0] slb = {1'b0, L[1:0]};
    wire [2:0] spb = {1'b0, write_fifo_used[1:0]};
    wire rdi = b1 | ((wfu >= {3'd0, slb}) & (sle | see)) | ((wfu >= {3'd0, spb}) & spe) | (wfu >= {3'd0, mbc});
    wire rq = (length >= {27'd0, mbc, 2'b00}) & ~b1 &
              (((wfu > {3'd0, slb}) & (sle | see)) | ((wfu > {3'd0, spb}) & spe) | (wfu > {3'd0, mbc}));
    wire bbq = write_in & (bc == 3'd1) & ~waitrequest & rq;
    wire bb = (write_in & idle & rdi) | bbq;
    wire [3:0] sel = {spe, see, sle, b1};
    reg [2:0] ibc;
    always @(*) begin
        case (sel)
            4'b0001: ibc = 3'd1;
            4'b0010: ibc = slb;
            4'b0100: ibc = slb;
            4'b1000: ibc = spb;
            default: ibc = mbc;
        endcase
    end

    assign address_out = ad;
    assign write_out = ~idle;
    assign burst_count = ibd;
    assign stall = idle;
    assign reset_taken = sw_reset & idle;
    assign stopped = sw_stop & idle;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            pc <= 1'b0; ad <= 32'd0; bc <= 3'd0; ibd <= 3'd0;
        end else begin
            if (pc & (wfu == 6'd0)) pc <= 1'b0;
            else if (eop & ready & valid) pc <= 1'b1;
            if (bb) begin
                ad <= bbq ? address_in + 32'd4 : address_in;
                ibd <= ibc;
            end
            if (bb & ~sw_reset & ~sw_stop) bc <= ibc;
            else if (~idle & ~waitrequest) bc <= bc - 3'd1;
        end
    end
endmodule
