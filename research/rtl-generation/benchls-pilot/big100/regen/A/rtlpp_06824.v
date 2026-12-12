module rtlpp_06824 (
    input  wire        clk,
    input  wire        rstn,
    input  wire        tic_enable,
    input  wire [28:0] f_control,
    output reg  [31:0] carrier_val,
    output reg         i_sign,
    output reg         i_mag,
    output reg         q_sign,
    output reg         q_mag
);
    reg [29:0] acc;
    reg [21:0] cyc;
    wire [30:0] S = {1'b0, acc} + {2'b00, f_control};
    wire carry = S[30];
    wire [3:0] K = S[29:26];

    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            acc <= 30'd0;
            cyc <= 22'd0;
        end else begin
            acc <= S[29:0];
            if (tic_enable) cyc <= 22'd0;
            else if (carry) cyc <= cyc + 22'd1;
        end
    end
    always @(posedge clk) begin
        if (rstn && tic_enable) carrier_val <= {cyc, acc[29:20]};
    end

    always @* begin
        case (K)
            4'd15, 4'd0:  {i_sign, i_mag, q_sign, q_mag} = 4'b0011;
            4'd1,  4'd2:  {i_sign, i_mag, q_sign, q_mag} = 4'b1011;
            4'd3,  4'd4:  {i_sign, i_mag, q_sign, q_mag} = 4'b1110;
            4'd5,  4'd6:  {i_sign, i_mag, q_sign, q_mag} = 4'b1100;
            4'd7,  4'd8:  {i_sign, i_mag, q_sign, q_mag} = 4'b1001;
            4'd9,  4'd10: {i_sign, i_mag, q_sign, q_mag} = 4'b0001;
            4'd11, 4'd12: {i_sign, i_mag, q_sign, q_mag} = 4'b0100;
            default:      {i_sign, i_mag, q_sign, q_mag} = 4'b0110;
        endcase
    end
endmodule
