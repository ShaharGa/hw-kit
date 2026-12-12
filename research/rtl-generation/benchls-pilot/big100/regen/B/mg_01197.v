module mg_01197 (
    input  wire [15:0] A,
    input  wire [15:0] B,
    input  wire [3:0]  sel,
    output wire [15:0] Y,
    output wire [15:0] flags
);
    reg [15:0] R;
    reg C, V;
    wire [16:0] add = {1'b0, A} + {1'b0, B};
    wire [15:0] sub = A - B;
    wire lt = (A < B);
    always @(*) begin
        C = 1'b0; V = 1'b0;
        case (sel)
            4'd1: R = A & B;
            4'd2: R = A | B;
            4'd3: R = A ^ B;
            4'd5: begin R = add[15:0]; C = add[16]; V = (A[15] == B[15]) & (add[15] != A[15]); end
            4'd9, 4'd11: begin R = sub; C = lt; V = (A[15] != B[15]) & (sub[15] != A[15]); end
            4'd13: R = B;
            4'd15: R = {B[7:0], 8'd0};
            default: R = A;
        endcase
    end
    wire k = (sel == 4'd11);
    assign Y = k ? A : R;
    assign flags = {8'd0, k & R[15], k & (R == 16'd0), V, 2'b00, k & lt, 1'b0, C};
endmodule
