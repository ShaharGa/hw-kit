module mg_00066 (
    input  wire       clk,
    input  wire       rx,
    output wire       tx,
    input  wire [7:0] data_i,
    output wire [7:0] data_o,
    input  wire       ack_i,
    output wire       ack_o,
    output wire       pop_o
);
    reg [10:0] div;
    reg [3:0]  baudcnt;
    reg        baud_tick;
    reg [1:0]  hist;
    reg [4:0]  bitcnt, ones;
    reg [7:0]  rxbuf;
    reg [3:0]  frame;
    reg        pop_r;
    reg [3:0]  txcnt;
    reg [10:0] txbuf;

    wire tick16 = (div == 11'd0);
    wire rise = (hist == 2'b01);
    wire fall = (hist == 2'b10);
    wire next_bit = (bitcnt == 5'd17) | rise | fall;
    wire cur_bit = (ones > 5'd8);

    assign data_o = rxbuf;
    assign ack_o = pop_r;
    assign pop_o = (txcnt > 4'd9);
    assign tx = txbuf[0];

    always @(posedge clk) begin
        div <= tick16 ? 11'd325 : div - 11'd1;
        if (tick16) baudcnt <= baudcnt + 4'd1;
        baud_tick <= tick16 & (baudcnt == 4'd0);
        hist <= {hist[0], rx};
        if (next_bit) begin
            bitcnt <= 5'd0; ones <= 5'd0;
        end else if (tick16) begin
            bitcnt <= bitcnt + 5'd1;
            if (hist[0]) ones <= ones + 5'd1;
        end
        if (next_bit) begin
            rxbuf <= {cur_bit, rxbuf[7:1]};
            if (frame > 4'd8) begin
                if (fall) frame <= 4'd0;
            end else frame <= frame + 4'd1;
        end
        pop_r <= next_bit & (frame == 4'd8);
        if (ack_i) txcnt <= 4'd0;
        else if (baud_tick) txcnt <= txcnt + 4'd1;
        if (ack_i) txbuf <= {1'b1, data_i, 1'b0, 1'b1};
        else if (baud_tick) txbuf <= {1'b0, 1'b1, txbuf[9:1]};
    end
endmodule
