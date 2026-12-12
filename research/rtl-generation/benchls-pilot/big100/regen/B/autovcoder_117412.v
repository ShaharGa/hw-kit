module autovcoder_117412 (
    input  wire        clock_25,
    input  wire        clock_maior,
    input  wire        rst,
    input  wire [15:0] v0,
    input  wire [15:0] v1,
    input  wire [15:0] v2,
    input  wire [15:0] v3,
    input  wire [4:0]  sp0,
    input  wire [4:0]  sp1,
    input  wire [4:0]  sp2,
    input  wire [4:0]  sp3,
    input  wire [23:0] data_color,
    input  wire        att_color,
    output wire [7:0]  red,
    output wire [7:0]  green,
    output wire [7:0]  blue
);

reg [1:0] st, ns;
reg [4:0] el, nel;
reg [3:0] cnt, ncnt;
reg [23:0] CM [0:31];
reg [15:0] S0, S1, S2, S3;
reg [4:0] P0, P1, P2, P3;
reg start;
reg white;
reg [4:0] sel;
wire [3:0] b = 4'd15 - el[3:0];

always @* begin
    ns = st; nel = el; ncnt = cnt; white = 1'b1; sel = 5'd0;
    case (st)
    2'd0: ns = 2'd1;
    2'd1: if (el == 5'd31) begin ns = 2'd3; nel = 5'd0; end
          else begin ns = 2'd1; nel = el + 5'd1; end
    2'd3: if (start) begin
              if (cnt == 4'd15) ns = 2'd2;
              else begin ns = 2'd3; ncnt = cnt + 4'd1; end
          end
    default: begin
        if (att_color) begin ns = 2'd1; nel = 5'd0; end
        else begin
            ns = 2'd2; nel = el + 5'd1;
            if (S0[b]) begin white = 1'b0; sel = P0; end
            else if (S1[b]) begin white = 1'b0; sel = P1; end
            else if (S2[b]) begin white = 1'b0; sel = P2; end
            else if (S3[b]) begin white = 1'b0; sel = P3; end
        end
    end
    endcase
end

wire [23:0] col = white ? 24'd0 : CM[sel];
assign red = col[23:16];
assign green = col[15:8];
assign blue = col[7:0];

always @(posedge clock_25) begin
    if (rst) begin
        st <= 2'd0; el <= 5'd0; cnt <= 4'd0;
    end else begin
        st <= ns; el <= nel; cnt <= ncnt;
        if (ns == 2'd1) CM[nel] <= data_color;
    end
end

always @(posedge clock_maior) begin
    if (!rst) begin
        S0 <= v0; S1 <= v1; S2 <= v2; S3 <= v3;
        P0 <= sp0; P1 <= sp1; P2 <= sp2; P3 <= sp3;
        start <= (ns == 2'd3);
    end
end

endmodule
