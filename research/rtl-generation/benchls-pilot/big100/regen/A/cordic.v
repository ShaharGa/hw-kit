module cordic #(
    parameter WIDTH = 16
) (
    input  wire clk,
    input  wire sclr,
    input  wire xi,
    input  wire yi,
    input  wire zi,
    input  wire rot,
    output wire valid,
    output wire xo,
    output wire yo,
    output wire zo
);
    reg [3:0] R, B;
    reg S, M, D;
    reg [15:0] X, Y, Z, A;
    reg lastx, lasty;
    wire xsum, ysum, zsum;
    wire first = (B == 4'd15);
    wire xshift = S ? lastx : X[R];
    wire yshift = S ? lasty : Y[R];

    assign valid = M;
    assign xo = X[0];
    assign yo = Y[0];
    assign zo = Z[0];

    iter_addsub xadd (.clk(clk), .sclr(sclr), .a(X[0]), .b(yshift), .first(first), .sub(D),  .sum(xsum));
    iter_addsub yadd (.clk(clk), .sclr(sclr), .a(Y[0]), .b(xshift), .first(first), .sub(~D), .sum(ysum));
    iter_addsub zadd (.clk(clk), .sclr(sclr), .a(Z[0]), .b(A[0]),   .first(first), .sub(D),  .sum(zsum));

    reg [15:0] aconst;
    always @* begin
        case (R)
            4'd13: aconst = 16'h3243;
            4'd0:  aconst = 16'h1DAC;
            4'd1:  aconst = 16'h0FAD;
            4'd2:  aconst = 16'h07F5;
            4'd3:  aconst = 16'h03FE;
            4'd4:  aconst = 16'h01FF;
            4'd5:  aconst = 16'h00FF;
            4'd6:  aconst = 16'h007F;
            4'd7:  aconst = 16'h003F;
            4'd8:  aconst = 16'h001F;
            4'd9:  aconst = 16'h000F;
            4'd10: aconst = 16'h0007;
            4'd11: aconst = 16'h0003;
            4'd12: aconst = 16'h0001;
            default: aconst = 16'h0000;
        endcase
    end

    always @(posedge clk) begin
        if (sclr) begin
            R <= 4'd0; B <= 4'd15; S <= 1'b0; M <= 1'b0;
            X <= 16'd0; Y <= 16'd0; Z <= 16'd0; A <= 16'd0;
            lastx <= 1'b0; lasty <= 1'b0; D <= 1'b0;
        end else begin
            B <= B - 4'd1;
            if (B == R) S <= 1'b1;
            if (B == 4'd0) begin
                M <= (R == 4'd12);
                S <= 1'b0;
                R <= M ? 4'd0 : R + 4'd1;
                if (rot) D <= ~(M ? zi : zsum);
                else D <= (M ? yi : ysum);
                A <= aconst;
            end else begin
                A <= {1'b0, A[15:1]};
            end
            X <= {(M ? xi : xsum), X[15:1]};
            Y <= {(M ? yi : ysum), Y[15:1]};
            Z <= {(M ? zi : zsum), Z[15:1]};
            lastx <= xshift;
            lasty <= yshift;
        end
    end
endmodule
