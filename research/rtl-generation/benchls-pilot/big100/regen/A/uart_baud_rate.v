module uart_baud_rate (
    input  wire        clk,
    input  wire        rst,
    input  wire        en,
    input  wire [31:0] baud_division,
    output reg         baud_tick
);
    reg en_d1, en_d2;
    reg [31:0] cnt;
    always @(posedge clk) begin
        if (rst) begin
            en_d1 <= 1'b0; en_d2 <= 1'b0; cnt <= 32'd0; baud_tick <= 1'b0;
        end else begin
            en_d1 <= en;
            en_d2 <= en_d1;
            if (baud_division == 32'd0) begin
                cnt <= 32'd0; baud_tick <= 1'b0;
            end else if (en && !en_d2) begin
                cnt <= 32'd1;
            end else if (cnt == baud_division) begin
                cnt <= 32'd0; baud_tick <= 1'b1;
            end else begin
                cnt <= cnt + 32'd1; baud_tick <= 1'b0;
            end
        end
    end
endmodule
