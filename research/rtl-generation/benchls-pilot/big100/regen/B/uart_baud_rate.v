module uart_baud_rate (
    input  wire        clk,
    input  wire        rst,
    input  wire [31:0] baud_division,
    input  wire        en,
    output reg         baud_tick
);
    reg t, d;
    reg [31:0] cnt;
    always @(posedge clk) begin
        if (rst) begin
            t <= 1'b0; d <= 1'b0; cnt <= 32'd0; baud_tick <= 1'b0;
        end else begin
            t <= en;
            d <= t;
            if (baud_division == 32'd0) begin
                cnt <= 32'd0; baud_tick <= 1'b0;
            end else if (en & ~d) begin
                cnt <= 32'd1;
            end else if (cnt == baud_division) begin
                cnt <= 32'd0; baud_tick <= 1'b1;
            end else begin
                cnt <= cnt + 32'd1; baud_tick <= 1'b0;
            end
        end
    end
endmodule
