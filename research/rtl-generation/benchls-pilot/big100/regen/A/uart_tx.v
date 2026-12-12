module uart_tx (
    input  wire       clk,
    input  wire       rst,
    input  wire       baud_tick,
    input  wire       en,
    input  wire [7:0] ext_data_in,
    output reg        tx
);

localparam [1:0] IDLE = 2'd0, START = 2'd1, DATA = 2'd2, STOP = 2'd3;

reg [1:0] state, next_state;
reg [3:0] c16;
reg p16;
reg [2:0] c8;
reg p8;
reg [7:0] d;

always @(posedge clk) begin
    if (rst) state <= IDLE;
    else state <= next_state;
end

always @(posedge clk) begin
    if (rst) begin
        c16 <= 4'd0;
        p16 <= 1'b0;
    end else if (!baud_tick) begin
        p16 <= 1'b0;
    end else if (state == IDLE) begin
        c16 <= 4'd0;
        p16 <= 1'b0;
    end else if (c16 == 4'd15) begin
        c16 <= 4'd0;
        p16 <= 1'b1;
    end else begin
        c16 <= c16 + 4'd1;
        p16 <= 1'b0;
    end
end

always @(posedge clk) begin
    if (rst) begin
        c8 <= 3'd0;
        p8 <= 1'b0;
        d <= 8'd0;
    end else if (state != DATA) begin
        c8 <= 3'd0;
        p8 <= 1'b0;
        d <= ext_data_in;
    end else if (baud_tick && c16 == 4'd15) begin
        if (c8 == 3'd7) begin
            c8 <= 3'd0;
            p8 <= 1'b1;
        end else begin
            c8 <= c8 + 3'd1;
            p8 <= 1'b0;
            d <= {d[6:0], 1'b0};
        end
    end else begin
        p8 <= 1'b0;
    end
end

always @* begin
    next_state = state;
    case (state)
        IDLE:  if (en) next_state = START;
        START: if (p16) next_state = DATA;
        DATA:  if (p8) next_state = STOP;
        STOP:  if (p16) next_state = IDLE;
    endcase
    if (rst) next_state = IDLE;
end

always @* begin
    if (!rst) begin
        case (state)
            IDLE:  tx = 1'b1;
            START: tx = 1'b0;
            DATA:  tx = d[7];
            STOP:  tx = 1'b1;
        endcase
    end
end

endmodule
