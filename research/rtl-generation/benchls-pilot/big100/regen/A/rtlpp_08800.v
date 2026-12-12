module rtlpp_08800 #(
    parameter c_parameter = 8
) (
    input  wire               clock,
    input  wire signed [31:0] angle,
    input  wire signed [7:0]  Xin,
    input  wire signed [7:0]  Yin,
    output reg  [8:0]         Xout,
    output reg  [8:0]         Yout
);

wire [31:0] atan_table [0:6];
assign atan_table[0] = 32'h20000000;
assign atan_table[1] = 32'h12E4051D;
assign atan_table[2] = 32'h09FB385B;
assign atan_table[3] = 32'h051111D4;
assign atan_table[4] = 32'h028B0D43;
assign atan_table[5] = 32'h0145D7E1;
assign atan_table[6] = 32'h00A2F61E;

reg signed [8:0]  X0, X1, X2, X3, X4, X5, X6, X7;
reg signed [8:0]  Y0, Y1, Y2, Y3, Y4, Y5, Y6, Y7;
reg signed [31:0] Z0, Z1, Z2, Z3, Z4, Z5, Z6, Z7;

wire signed [8:0] xin_e = {Xin[7], Xin};
wire signed [8:0] yin_e = {Yin[7], Yin};

always @(posedge clock) begin
    case (angle[31:30])
        2'b00, 2'b11: begin
            X0 <= xin_e;
            Y0 <= yin_e;
            Z0 <= angle;
        end
        2'b01: begin
            X0 <= -yin_e;
            Y0 <= xin_e;
            Z0 <= {2'b00, angle[29:0]};
        end
        default: begin
            X0 <= yin_e;
            Y0 <= -xin_e;
            Z0 <= {2'b11, angle[29:0]};
        end
    endcase
end

always @(posedge clock) begin
    if (Z0[31]) begin
        X1 <= X0 + (Y0 >>> 0);
        Y1 <= Y0 - (X0 >>> 0);
        Z1 <= Z0 + atan_table[0];
    end else begin
        X1 <= X0 - (Y0 >>> 0);
        Y1 <= Y0 + (X0 >>> 0);
        Z1 <= Z0 - atan_table[0];
    end
end

always @(posedge clock) begin
    if (Z1[31]) begin
        X2 <= X1 + (Y1 >>> 1);
        Y2 <= Y1 - (X1 >>> 1);
        Z2 <= Z1 + atan_table[1];
    end else begin
        X2 <= X1 - (Y1 >>> 1);
        Y2 <= Y1 + (X1 >>> 1);
        Z2 <= Z1 - atan_table[1];
    end
end

always @(posedge clock) begin
    if (Z2[31]) begin
        X3 <= X2 + (Y2 >>> 2);
        Y3 <= Y2 - (X2 >>> 2);
        Z3 <= Z2 + atan_table[2];
    end else begin
        X3 <= X2 - (Y2 >>> 2);
        Y3 <= Y2 + (X2 >>> 2);
        Z3 <= Z2 - atan_table[2];
    end
end

always @(posedge clock) begin
    if (Z3[31]) begin
        X4 <= X3 + (Y3 >>> 3);
        Y4 <= Y3 - (X3 >>> 3);
        Z4 <= Z3 + atan_table[3];
    end else begin
        X4 <= X3 - (Y3 >>> 3);
        Y4 <= Y3 + (X3 >>> 3);
        Z4 <= Z3 - atan_table[3];
    end
end

always @(posedge clock) begin
    if (Z4[31]) begin
        X5 <= X4 + (Y4 >>> 4);
        Y5 <= Y4 - (X4 >>> 4);
        Z5 <= Z4 + atan_table[4];
    end else begin
        X5 <= X4 - (Y4 >>> 4);
        Y5 <= Y4 + (X4 >>> 4);
        Z5 <= Z4 - atan_table[4];
    end
end

always @(posedge clock) begin
    if (Z5[31]) begin
        X6 <= X5 + (Y5 >>> 5);
        Y6 <= Y5 - (X5 >>> 5);
        Z6 <= Z5 + atan_table[5];
    end else begin
        X6 <= X5 - (Y5 >>> 5);
        Y6 <= Y5 + (X5 >>> 5);
        Z6 <= Z5 - atan_table[5];
    end
end

always @(posedge clock) begin
    if (Z6[31]) begin
        X7 <= X6 + (Y6 >>> 6);
        Y7 <= Y6 - (X6 >>> 6);
        Z7 <= Z6 + atan_table[6];
    end else begin
        X7 <= X6 - (Y6 >>> 6);
        Y7 <= Y6 + (X6 >>> 6);
        Z7 <= Z6 - atan_table[6];
    end
end

always @(posedge clock) begin
    Xout <= X7 + 9'd128;
    Yout <= Y7 + 9'd128;
end

endmodule
