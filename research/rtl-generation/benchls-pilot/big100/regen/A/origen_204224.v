module origen_204224 (
    input  wire       clk,
    input  wire       gameEnd,
    output reg  [7:0] led
);

always @(posedge clk) begin
    if (!gameEnd) begin
        case (led)
            8'b10000001: led <= 8'b01000010;
            8'b01000010: led <= 8'b00100100;
            8'b00100100: led <= 8'b00011000;
            8'b00011000: led <= 8'b00110000;
            8'b00110000: led <= 8'b00000011;
            8'b00000011: led <= 8'b11000000;
            8'b11000000: led <= 8'b00001100;
            8'b00001100: led <= 8'b10000001;
            default:     led <= 8'b10000001;
        endcase
    end else begin
        case (led)
            8'b10000000: led <= 8'b01000000;
            8'b01000000: led <= 8'b00100000;
            8'b00100000: led <= 8'b00010000;
            8'b00010000: led <= 8'b00001000;
            8'b00001000: led <= 8'b00000100;
            8'b00000100: led <= 8'b00000010;
            8'b00000010: led <= 8'b00000001;
            8'b00000001: led <= 8'b10000000;
            default:     led <= 8'b10000000;
        endcase
    end
end

endmodule
