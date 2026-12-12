module uart_tx (
    input  wire       clk,
    input  wire       rst,
    input  wire       baud_tick,
    input  wire [7:0] ext_data_in,
    input  wire       en,
    output reg        tx
);

reg [1:0] st;
reg [3:0] c16;
reg i16;
reg [2:0] c8;
reg i8;
reg [7:0] d;

always @* begin
    if (!rst) begin
        case (st)
        2'd0: tx = 1'b1;
        2'd1: tx = 1'b0;
        2'd2: tx = d[7];
        default: tx = 1'b1;
        endcase
    end
end

always @(posedge clk) begin
    if (rst) begin
        st <= 2'd0; c16 <= 4'd0; i16 <= 1'b0; c8 <= 3'd0; i8 <= 1'b0; d <= 8'd0;
    end else begin
        case (st)
        2'd0: if (en) st <= 2'd1;
        2'd1: if (i16) st <= 2'd2;
        2'd2: if (i8) st <= 2'd3;
        default: if (i16) st <= 2'd0;
        endcase
        if (st != 2'd2) begin
            c8 <= 3'd0; i8 <= 1'b0; d <= ext_data_in;
        end else if (baud_tick && c16 == 4'd15) begin
            if (c8 == 3'd7) begin c8 <= 3'd0; i8 <= 1'b1; end
            else begin c8 <= c8 + 3'd1; i8 <= 1'b0; d <= {d[6:0], 1'b0}; end
        end else
            i8 <= 1'b0;
        if (!baud_tick) i16 <= 1'b0;
        else if (st == 2'd0) begin c16 <= 4'd0; i16 <= 1'b0; end
        else if (c16 == 4'd15) begin c16 <= 4'd0; i16 <= 1'b1; end
        else begin c16 <= c16 + 4'd1; i16 <= 1'b0; end
    end
end

endmodule
