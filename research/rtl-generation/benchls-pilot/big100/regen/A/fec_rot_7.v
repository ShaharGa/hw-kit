module fec_rot_7 (
    input  wire [31:0] c,
    output reg  [31:0] co
);

integer i, j;
always @* begin
    co = {c[24:0], 7'd0};
    for (j = 0; j < 7; j = j + 1) begin
        co[j]      = co[j]      ^ c[25+j];
        co[j + 2]  = co[j + 2]  ^ c[25+j];
        co[j + 11] = co[j + 11] ^ c[25+j];
        co[j + 21] = co[j + 21] ^ c[25+j];
        co[j + 23] = co[j + 23] ^ c[25+j];
    end
end

endmodule
