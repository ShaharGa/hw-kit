module fec_rot_13 (
    input  wire [31:0] c,
    output wire [31:0] co
);
    assign co[0]  = c[19] ^ c[28] ^ c[30];
    assign co[1]  = c[20] ^ c[29] ^ c[31];
    assign co[2]  = c[19] ^ c[21] ^ c[28];
    assign co[3]  = c[20] ^ c[22] ^ c[29];
    assign co[4]  = c[21] ^ c[23] ^ c[30];
    assign co[5]  = c[22] ^ c[24] ^ c[31];
    genvar k;
    generate
        for (k = 6; k <= 10; k = k + 1) begin : g1
            assign co[k] = c[k+17] ^ c[k+19];
        end
        for (k = 13; k <= 20; k = k + 1) begin : g2
            assign co[k] = c[k-13] ^ c[k+8];
        end
        for (k = 27; k <= 31; k = k + 1) begin : g3
            assign co[k] = c[k-13] ^ c[k-4] ^ c[k-2];
        end
    endgenerate
    assign co[11] = c[19];
    assign co[12] = c[20];
    assign co[21] = c[8]  ^ c[19] ^ c[28] ^ c[29] ^ c[30];
    assign co[22] = c[9]  ^ c[20] ^ c[29] ^ c[30] ^ c[31];
    assign co[23] = c[10] ^ c[19] ^ c[21] ^ c[28] ^ c[31];
    assign co[24] = c[11] ^ c[20] ^ c[22] ^ c[29];
    assign co[25] = c[12] ^ c[21] ^ c[23] ^ c[30];
    assign co[26] = c[13] ^ c[22] ^ c[24] ^ c[31];
endmodule
