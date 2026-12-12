module rtlpp_10942 #(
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
    reg        pkt_complete;
    reg [31:0] addr_d;
    reg [2:0]  burst_counter;
    reg [2:0]  burst_count_d;

    wire idle = (burst_counter == 3'd0);
    wire decrement = ~idle & ~waitrequest;
    wire [1:0] boff = address_in[3:2];
    wire [31:0] L = length >> 2;
    wire [31:0] mbc_m1 = {29'd0, max_burst_count} - 32'd1;
    wire burst_of_one = short_first_access_enable | short_last_access_enable |
                        short_first_and_last_access_enable | early_termination |
                        (idle & (boff != 2'd0)) |
                        (~idle & ({30'd0, boff} != mbc_m1));
    wire L_lt = (L < {29'd0, max_burst_count});
    wire short_len_en = L_lt & ~eop_enabled & ~burst_of_one;
    wire short_et_en = L_lt & eop_enabled & ~burst_of_one;
    wire short_pkt_en = ~short_et_en & eop_enabled & pkt_complete &
                        (write_fifo_used < {3'd0, max_burst_count}) & ~burst_of_one;
    wire [2:0] short_len_val = {1'b0, L[1:0]};
    wire [2:0] short_pkt_val = {1'b0, write_fifo_used[1:0]};

    wire rdy_idle = burst_of_one |
                    ((write_fifo_used >= {3'd0, short_len_val}) & short_len_en) |
                    ((write_fifo_used >= {3'd0, short_len_val}) & short_et_en) |
                    ((write_fifo_used >= {3'd0, short_pkt_val}) & short_pkt_en) |
                    (write_fifo_used >= {3'd0, max_burst_count});
    wire [33:0] mbc_bytes = {31'd0, max_burst_count} << 2;
    wire rdy_quick = ({2'b00, length} >= mbc_bytes) & ~burst_of_one &
                    (((write_fifo_used > {3'd0, short_len_val}) & short_len_en) |
                     ((write_fifo_used > {3'd0, short_len_val}) & short_et_en) |
                     ((write_fifo_used > {3'd0, short_pkt_val}) & short_pkt_en) |
                     (write_fifo_used > {3'd0, max_burst_count}));

    wire bb_idle = write_in & idle & rdy_idle;
    wire bb_quick = write_in & (burst_counter == 3'd1) & ~waitrequest & rdy_quick;
    wire bb = bb_idle | bb_quick;

    wire [3:0] sel = {short_pkt_en, short_et_en, short_len_en, burst_of_one};
    reg [2:0] int_bc;
    always @* begin
        case (sel)
            4'b0001: int_bc = 3'd1;
            4'b0010, 4'b0100: int_bc = short_len_val;
            4'b1000: int_bc = short_pkt_val;
            default: int_bc = max_burst_count;
        endcase
    end

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            pkt_complete <= 0; addr_d <= 0; burst_counter <= 0; burst_count_d <= 0;
        end else begin
            if (pkt_complete & (write_fifo_used == 6'd0)) pkt_complete <= 1'b0;
            else if (eop & ready & valid) pkt_complete <= 1'b1;
            if (bb) begin
                addr_d <= bb_quick ? (address_in + 32'd4) : address_in;
                burst_count_d <= int_bc;
            end
            if (bb & ~sw_reset & ~sw_stop) burst_counter <= int_bc;
            else if (decrement) burst_counter <= burst_counter - 3'd1;
        end
    end

    assign address_out = addr_d;
    assign burst_count = burst_count_d;
    assign write_out = ~idle;
    assign stall = idle;
    assign reset_taken = sw_reset & idle;
    assign stopped = sw_stop & idle;
endmodule
