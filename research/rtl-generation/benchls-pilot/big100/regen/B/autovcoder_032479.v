module autovcoder_032479 (
    input  wire [3:0] DATA_IN,
    output reg  [6:0] SEG_OUT
);

always @* begin
    case (DATA_IN)
    4'h0: SEG_OUT = 7'h40;
    4'h1: SEG_OUT = 7'h79;
    4'h2: SEG_OUT = 7'h24;
    4'h3: SEG_OUT = 7'h30;
    4'h4: SEG_OUT = 7'h19;
    4'h5: SEG_OUT = 7'h12;
    4'h6: SEG_OUT = 7'h02;
    4'h7: SEG_OUT = 7'h78;
    4'h8: SEG_OUT = 7'h00;
    4'h9: SEG_OUT = 7'h10;
    4'hA: SEG_OUT = 7'h08;
    4'hB: SEG_OUT = 7'h03;
    4'hC: SEG_OUT = 7'h46;
    4'hD: SEG_OUT = 7'h21;
    4'hE: SEG_OUT = 7'h06;
    default: SEG_OUT = 7'h0E;
    endcase
end

endmodule
