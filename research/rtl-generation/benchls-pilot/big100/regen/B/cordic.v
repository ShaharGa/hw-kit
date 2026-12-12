module cordic #(
    parameter WIDTH = 16
)(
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
    reg [3:0] rn, bl;
    reg se, rnm, d, lx, ly, cx, cy, cz;
    reg [15:0] x, y, z, zrom;

    wire first = (bl == 4'd15);
    wire xs = se ? lx : x[rn];
    wire ys = se ? ly : y[rn];

    wire xb = ys ^ d;
    wire xci = first ? d : cx;
    wire xsum = x[0] ^ xb ^ xci;
    wire xc_n = (x[0] & xb) | (x[0] & xci) | (xb & xci);

    wire ysub = ~d;
    wire yb = xs ^ ysub;
    wire yci = first ? ysub : cy;
    wire ysum = y[0] ^ yb ^ yci;
    wire yc_n = (y[0] & yb) | (y[0] & yci) | (yb & yci);

    wire zb = zrom[0] ^ d;
    wire zci = first ? d : cz;
    wire zsum = z[0] ^ zb ^ zci;
    wire zc_n = (z[0] & zb) | (z[0] & zci) | (zb & zci);

    wire nx = rnm ? xi : xsum;
    wire ny = rnm ? yi : ysum;
    wire nz = rnm ? zi : zsum;

    reg [15:0] rom;
    always @(*) begin
        case (rn)
            4'd0:  rom = 16'h1DAC;
            4'd1:  rom = 16'h0FAD;
            4'd2:  rom = 16'h07F5;
            4'd3:  rom = 16'h03FE;
            4'd4:  rom = 16'h01FF;
            4'd5:  rom = 16'h00FF;
            4'd6:  rom = 16'h007F;
            4'd7:  rom = 16'h003F;
            4'd8:  rom = 16'h001F;
            4'd9:  rom = 16'h000F;
            4'd10: rom = 16'h0007;
            4'd11: rom = 16'h0003;
            4'd12: rom = 16'h0001;
            4'd13: rom = 16'h3243;
            default: rom = 16'h0000;
        endcase
    end

    assign valid = rnm;
    assign xo = x[0];
    assign yo = y[0];
    assign zo = z[0];

    always @(posedge clk) begin
        if (sclr) begin
            rn <= 4'd0; bl <= 4'd15; se <= 1'b0; rnm <= 1'b0;
            x <= 16'd0; y <= 16'd0; z <= 16'd0; zrom <= 16'd0;
            d <= 1'b0; lx <= 1'b0; ly <= 1'b0; cx <= 1'b0; cy <= 1'b0; cz <= 1'b0;
        end else begin
            bl <= bl - 4'd1;
            cx <= xc_n; cy <= yc_n; cz <= zc_n;
            x <= {nx, x[15:1]};
            y <= {ny, y[15:1]};
            z <= {nz, z[15:1]};
            lx <= xs; ly <= ys;
            if (bl == 4'd0) begin
                d <= rot ? ~nz : ny;
                zrom <= rom;
                se <= 1'b0;
                rnm <= (rn == 4'd12);
                rn <= rnm ? 4'd0 : rn + 4'd1;
            end else begin
                zrom <= {1'b0, zrom[15:1]};
                if (bl == rn) se <= 1'b1;
            end
        end
    end
endmodule
