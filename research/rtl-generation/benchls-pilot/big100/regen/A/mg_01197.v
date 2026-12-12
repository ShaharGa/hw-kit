module mg_01197 (
    input  wire [15:0] A,
    input  wire [15:0] B,
    input  wire [3:0]  sel,
    output reg  [15:0] Y,
    output reg  [15:0] flags
);
    reg [15:0] R;
    reg carry, ovf;
    reg [16:0] s;
    always @* begin
        carry = 1'b0; ovf = 1'b0; s = 17'd0;
        case (sel)
            4'd3: R = A ^ B;
            4'd1: R = A & B;
            4'd2: R = A | B;
            4'd5: begin
                s = {1'b0, A} + {1'b0, B};
                R = s[15:0];
                carry = s[16];
                ovf = (~A[15] & ~B[15] & R[15]) | (A[15] & B[15] & ~R[15]);
            end
            4'd9, 4'd11: begin
                s = {1'b0, A} + ~{1'b0, B} + 17'd1;
                R = s[15:0];
                carry = s[16];
                ovf = (~A[15] & B[15] & R[15]) | (A[15] & ~B[15] & ~R[15]);
            end
            4'd13: R = B;
            4'd15: R = {B[7:0], 8'd0};
            default: R = A;
        endcase
        flags = 16'd0;
        flags[0] = carry;
        flags[2] = (sel == 4'd11) && (A < B);
        flags[5] = ovf;
        flags[6] = (sel == 4'd11) && (R == 16'd0);
        flags[7] = (sel == 4'd11) && R[15];
        Y = (sel == 4'd11) ? A : R;
    end
endmodule
