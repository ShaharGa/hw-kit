module autovcoder_117412 (
    input  wire        clock_25,
    input  wire        clock_maior,
    input  wire        rst,
    input  wire        att_color,
    input  wire [15:0] v0,
    input  wire [15:0] v1,
    input  wire [15:0] v2,
    input  wire [15:0] v3,
    input  wire [4:0]  sp0,
    input  wire [4:0]  sp1,
    input  wire [4:0]  sp2,
    input  wire [4:0]  sp3,
    input  wire [23:0] data_color,
    output reg  [7:0]  red,
    output reg  [7:0]  green,
    output reg  [7:0]  blue
);

localparam [1:0] Inicio = 2'd0, Atualizando = 2'd1, Enviando = 2'd2, Sync = 2'd3;

reg [23:0] mem [0:31];
reg [15:0] S0, S1, S2, S3;
reg [4:0]  P0, P1, P2, P3;
reg        start;
reg [1:0]  state, next_state;
reg [4:0]  e, next_e;
reg [3:0]  cnt, next_cnt;

always @* begin
    next_state = state;
    next_e = e;
    next_cnt = cnt;
    case (state)
        Inicio: next_state = Atualizando;
        Atualizando: begin
            if (e == 5'd31) begin
                next_e = 5'd0;
                next_state = Sync;
            end else begin
                next_e = e + 5'd1;
            end
        end
        Sync: begin
            if (start) begin
                if (cnt == 4'd15) next_state = Enviando;
                else next_cnt = cnt + 4'd1;
            end
        end
        Enviando: begin
            if (att_color) begin
                next_e = 5'd0;
                next_state = Atualizando;
            end else begin
                next_e = e + 5'd1;
            end
        end
    endcase
end

always @(posedge clock_maior) begin
    if (!rst) begin
        S0 <= v0; S1 <= v1; S2 <= v2; S3 <= v3;
        P0 <= sp0; P1 <= sp1; P2 <= sp2; P3 <= sp3;
        start <= (next_state == Sync);
    end
end

always @(posedge clock_25) begin
    if (rst) begin
        state <= Inicio;
        e <= 5'd0;
        cnt <= 4'd0;
    end else begin
        state <= next_state;
        e <= next_e;
        cnt <= next_cnt;
        if (next_state == Atualizando)
            mem[next_e] <= data_color;
    end
end

wire [3:0] bitn = 4'd15 - e[3:0];
reg        hit;
reg [4:0]  caddr;
always @* begin
    hit = 1'b1;
    caddr = 5'd0;
    if (S0[bitn]) caddr = P0;
    else if (S1[bitn]) caddr = P1;
    else if (S2[bitn]) caddr = P2;
    else if (S3[bitn]) caddr = P3;
    else hit = 1'b0;
end

wire [23:0] pix = mem[caddr];
always @* begin
    if (state == Enviando && !att_color && hit) begin
        red = pix[23:16];
        green = pix[15:8];
        blue = pix[7:0];
    end else begin
        red = 8'd0;
        green = 8'd0;
        blue = 8'd0;
    end
end

endmodule
