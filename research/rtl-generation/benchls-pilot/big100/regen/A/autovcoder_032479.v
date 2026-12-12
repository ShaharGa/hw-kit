module autovcoder_032479 (
    input  wire [3:0] DATA_IN,
    output reg  [6:0] SEG_OUT
);

always @* begin
    case (DATA_IN)
        4'h0: SEG_OUT = 7'b1000000;
        4'h1: SEG_OUT = 7'b1111001;
        4'h2: SEG_OUT = 7'b0100100;
        4'h3: SEG_OUT = 7'b0110000;
        4'h4: SEG_OUT = 7'b0011001;
        4'h5: SEG_OUT = 7'b0010010;
        4'h6: SEG_OUT = 7'b0000010;
        4'h7: SEG_OUT = 7'b1111000;
        4'h8: SEG_OUT = 7'b0000000;
        4'h9: SEG_OUT = 7'b0010000;
        4'hA: SEG_OUT = 7'b0001000;
        4'hB: SEG_OUT = 7'b0000011;
        4'hC: SEG_OUT = 7'b1000110;
        4'hD: SEG_OUT = 7'b0100001;
        4'hE: SEG_OUT = 7'b0000110;
        default: SEG_OUT = 7'b0001110;
    endcase
end

endmodule
