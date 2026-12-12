module origen_204224 (
    input  wire       clk,
    input  wire       gameEnd,
    output reg  [7:0] led
);

always @(posedge clk) begin
    if (gameEnd) begin
        case (led)
        8'h80: led <= 8'h40;
        8'h40: led <= 8'h20;
        8'h20: led <= 8'h10;
        8'h10: led <= 8'h08;
        8'h08: led <= 8'h04;
        8'h04: led <= 8'h02;
        8'h02: led <= 8'h01;
        default: led <= 8'h80;
        endcase
    end else begin
        case (led)
        8'h81: led <= 8'h42;
        8'h42: led <= 8'h24;
        8'h24: led <= 8'h18;
        8'h18: led <= 8'h30;
        8'h30: led <= 8'h03;
        8'h03: led <= 8'hC0;
        8'hC0: led <= 8'h0C;
        default: led <= 8'h81;
        endcase
    end
end

endmodule
