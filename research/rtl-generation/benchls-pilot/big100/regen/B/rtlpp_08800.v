module rtlpp_08800 #(
    parameter c_parameter = 8
) (
    input  wire               clock,
    input  wire signed [31:0] angle,
    input  wire signed [7:0]  Xin,
    input  wire signed [7:0]  Yin,
    output reg         [8:0]  Xout,
    output reg         [8:0]  Yout
);

reg signed [8:0]  X [0:7];
reg signed [8:0]  Y [0:7];
reg signed [31:0] Z [0:7];

wire signed [8:0] xe = {Xin[7], Xin};
wire signed [8:0] ye = {Yin[7], Yin};

function [31:0] atan_tab;
    input integer k;
    begin
        case (k)
        0: atan_tab = 32'h20000000;
        1: atan_tab = 32'h12E4051D;
        2: atan_tab = 32'h09FB385B;
        3: atan_tab = 32'h051111D4;
        4: atan_tab = 32'h028B0D43;
        5: atan_tab = 32'h0145D7E1;
        default: atan_tab = 32'h00A2F61E;
        endcase
    end
endfunction

integer i;
always @(posedge clock) begin
    case (angle[31:30])
    2'b01: begin X[0] <= -ye; Y[0] <= xe; Z[0] <= {2'b00, angle[29:0]}; end
    2'b10: begin X[0] <= ye; Y[0] <= -xe; Z[0] <= {2'b11, angle[29:0]}; end
    default: begin X[0] <= xe; Y[0] <= ye; Z[0] <= angle; end
    endcase
    for (i = 0; i < 7; i = i + 1) begin
        if (Z[i][31]) begin
            X[i+1] <= X[i] + (Y[i] >>> i);
            Y[i+1] <= Y[i] - (X[i] >>> i);
            Z[i+1] <= Z[i] + atan_tab(i);
        end else begin
            X[i+1] <= X[i] - (Y[i] >>> i);
            Y[i+1] <= Y[i] + (X[i] >>> i);
            Z[i+1] <= Z[i] - atan_tab(i);
        end
    end
    Xout <= X[7] + 9'd128;
    Yout <= Y[7] + 9'd128;
end

endmodule
