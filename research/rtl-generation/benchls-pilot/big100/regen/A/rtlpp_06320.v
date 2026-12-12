module rtlpp_06320 #(
    parameter BURST_ENABLE = 1,
    parameter BURST_COUNT_WIDTH = 3,
    parameter WORD_SIZE = 4,
    parameter WORD_SIZE_LOG2 = 2,
    parameter ADDRESS_WIDTH = 32,
    parameter LENGTH_WIDTH = 32,
    parameter WRITE_FIFO_USED_WIDTH = 5,
    parameter BURST_WRAPPING_SUPPORT = 1
) (
    input  wire        clk,
    input  wire        reset,
    input  wire        sw_reset,
    input  wire        sw_stop,
    input  wire [31:0] length,
    input  wire        eop_enabled,
    input  wire        eop,
    input  wire        ready,
    input  wire        valid,
    input  wire        early_termination,
    input  wire [31:0] address_in,
    input  wire        write_in,
    input  wire [2:0]  max_burst_count,
    input  wire [5:0]  write_fifo_used,
    input  wire        waitrequest,
    input  wire        short_first_access_enable,
    input  wire        short_last_access_enable,
    input  wire        short_first_and_last_access_enable,
    output wire [31:0] address_out,
    output wire        write_out,
    output wire [2:0]  burst_count,
    output wire        stall,
    output wire        reset_taken,
    output wire        stopped
);

reg        packet_complete;
reg [31:0] address_d1;
reg [2:0]  burst_counter;
reg [2:0]  count_d1;

wire idle = (burst_counter == 3'd0);
wire [31:0] words = length >> 2;
wire [1:0] offset = address_in[3:2];
wire [31:0] mbc_m1 = {29'd0, max_burst_count} - 32'd1;

wire burst_of_one = short_first_access_enable | short_last_access_enable |
                    short_first_and_last_access_enable | early_termination |
                    (idle & (offset != 2'd0)) |
                    (~idle & ({30'd0, offset} != mbc_m1));

wire short_length = (words < {29'd0, max_burst_count}) & ~eop_enabled & ~burst_of_one;
wire short_early  = (words < {29'd0, max_burst_count}) &  eop_enabled & ~burst_of_one;
wire short_packet = ~short_early & eop_enabled & packet_complete &
                    ({1'b0, write_fifo_used} < {4'd0, max_burst_count}) & ~burst_of_one;

wire [2:0] sl_size = {1'b0, length[3:2]};
wire [2:0] sp_size = {1'b0, write_fifo_used[1:0]};

wire ready_idle = burst_of_one |
                  ((write_fifo_used >= {3'd0, sl_size}) & (short_length | short_early)) |
                  ((write_fifo_used >= {3'd0, sp_size}) & short_packet) |
                  (write_fifo_used >= {3'd0, max_burst_count});

wire ready_quick = (length >= ({29'd0, max_burst_count} << 2)) & ~burst_of_one &
                   (((write_fifo_used > {3'd0, sl_size}) & (short_length | short_early)) |
                    ((write_fifo_used > {3'd0, sp_size}) & short_packet) |
                    (write_fifo_used > {3'd0, max_burst_count}));

wire begin_idle  = write_in & idle & ready_idle;
wire begin_quick = write_in & (burst_counter == 3'd1) & ~waitrequest & ready_quick;
wire begin_any   = begin_idle | begin_quick;

wire [2:0] next_count = burst_of_one ? 3'd1 :
                        (short_length | short_early) ? sl_size :
                        short_packet ? sp_size : max_burst_count;

always @(posedge clk or posedge reset) begin
    if (reset) begin
        packet_complete <= 1'b0;
        address_d1 <= 32'd0;
        burst_counter <= 3'd0;
        count_d1 <= 3'd0;
    end else begin
        if (packet_complete && write_fifo_used == 6'd0)
            packet_complete <= 1'b0;
        else if (eop & ready & valid)
            packet_complete <= 1'b1;

        if (begin_any) begin
            address_d1 <= begin_quick ? (address_in + 32'd4) : address_in;
            count_d1 <= next_count;
        end

        if (begin_any && !sw_reset && !sw_stop)
            burst_counter <= next_count;
        else if (!idle && !waitrequest)
            burst_counter <= burst_counter - 3'd1;
    end
end

assign address_out = address_d1;
assign burst_count = count_d1;
assign write_out = ~idle;
assign stall = idle;
assign reset_taken = sw_reset & idle;
assign stopped = sw_stop & idle;

endmodule
