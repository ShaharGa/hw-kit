module rtlpp_10673 (
    input  wire        clk,
    input  wire        reset_n,
    input  wire [3:0]  address,
    input  wire        chipselect,
    input  wire        write_n,
    input  wire [15:0] writedata,
    output reg  [15:0] readdata,
    output wire        irq
);

reg [15:0] P0, P1, P2, P3;
reg [3:0] ctrl;
reg [63:0] snap, cnt;
reg force_reload, run, zd, to;

wire wen = chipselect & ~write_n;
wire wr0 = wen & (address == 4'd0);
wire wr1 = wen & (address == 4'd1);
wire wr2 = wen & (address == 4'd2);
wire wr3 = wen & (address == 4'd3);
wire wr4 = wen & (address == 4'd4);
wire wr5 = wen & (address == 4'd5);
wire wsnap = wen & (address >= 4'd6) & (address <= 4'd9);
wire wper = wr2 | wr3 | wr4 | wr5;
wire z = (cnt == 64'd0);
wire start = wr1 & writedata[2];
wire stop = (wr1 & writedata[3]) | force_reload | (z & ~ctrl[1]);

assign irq = to & ctrl[0];

reg [15:0] mux;
always @* begin
    case (address)
    4'd0: mux = {14'd0, run, to};
    4'd1: mux = {12'd0, ctrl};
    4'd2: mux = P0;
    4'd3: mux = P1;
    4'd4: mux = P2;
    4'd5: mux = P3;
    4'd6: mux = snap[15:0];
    4'd7: mux = snap[31:16];
    4'd8: mux = snap[47:32];
    4'd9: mux = snap[63:48];
    default: mux = 16'd0;
    endcase
end

always @(posedge clk or negedge reset_n) begin
    if (!reset_n) begin
        P0 <= 16'hC34F; P1 <= 16'd0; P2 <= 16'd0; P3 <= 16'd0;
        ctrl <= 4'd0; snap <= 64'd0; force_reload <= 1'b0;
        cnt <= 64'hC34F; run <= 1'b0; zd <= 1'b0; to <= 1'b0; readdata <= 16'd0;
    end else begin
        readdata <= mux;
        if (run | force_reload)
            cnt <= (z | force_reload) ? {P3, P2, P1, P0} : cnt - 64'd1;
        if (start) run <= 1'b1;
        else if (stop) run <= 1'b0;
        if (wr0) to <= 1'b0;
        else if (z & ~zd) to <= 1'b1;
        zd <= z;
        if (wsnap) snap <= cnt;
        force_reload <= wper;
        if (wr2) P0 <= writedata;
        if (wr3) P1 <= writedata;
        if (wr4) P2 <= writedata;
        if (wr5) P3 <= writedata;
        if (wr1) ctrl <= writedata[3:0];
    end
end

endmodule
