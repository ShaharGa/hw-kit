module rtlpp_06554 (
    input  wire        clk,
    input  wire        reset_n,
    input  wire [3:0]  address,
    input  wire        chipselect,
    input  wire        write_n,
    input  wire [15:0] writedata,
    output wire        irq,
    output reg  [15:0] readdata
);
    reg [63:0] cnt;
    reg [15:0] p0, p1, p2, p3;
    reg fr, run, dz, to;
    reg [63:0] snap;
    reg [3:0] ctrl;

    wire w = chipselect & ~write_n;
    wire we0 = w & (address == 4'd0);
    wire we1 = w & (address == 4'd1);
    wire we2 = w & (address == 4'd2);
    wire we3 = w & (address == 4'd3);
    wire we4 = w & (address == 4'd4);
    wire we5 = w & (address == 4'd5);
    wire we_snap = w & (address >= 4'd6) & (address <= 4'd9);
    wire z = (cnt == 64'd0);
    wire [63:0] load = {p3, p2, p1, p0};
    wire start = we1 & writedata[2];
    wire stop = (we1 & writedata[3]) | fr | (z & ~ctrl[1]);

    assign irq = to & ctrl[0];

    reg [15:0] mux;
    always @(*) begin
        case (address)
            4'd0: mux = {14'b0, run, to};
            4'd1: mux = {12'b0, ctrl};
            4'd2: mux = p0;
            4'd3: mux = p1;
            4'd4: mux = p2;
            4'd5: mux = p3;
            4'd6: mux = snap[15:0];
            4'd7: mux = snap[31:16];
            4'd8: mux = snap[47:32];
            4'd9: mux = snap[63:48];
            default: mux = 16'd0;
        endcase
    end

    always @(posedge clk or negedge reset_n) begin
        if (!reset_n) begin
            cnt <= 64'hC34F; p0 <= 16'hC34F; p1 <= 16'd0; p2 <= 16'd0; p3 <= 16'd0;
            fr <= 1'b0; run <= 1'b0; dz <= 1'b0; to <= 1'b0; snap <= 64'd0;
            ctrl <= 4'd0; readdata <= 16'd0;
        end else begin
            if (run | fr) cnt <= (z | fr) ? load : cnt - 64'd1;
            if (we2) p0 <= writedata;
            if (we3) p1 <= writedata;
            if (we4) p2 <= writedata;
            if (we5) p3 <= writedata;
            fr <= we2 | we3 | we4 | we5;
            if (start) run <= 1'b1;
            else if (stop) run <= 1'b0;
            dz <= z;
            if (we0) to <= 1'b0;
            else if (z & ~dz) to <= 1'b1;
            if (we_snap) snap <= cnt;
            if (we1) ctrl <= writedata[3:0];
            readdata <= mux;
        end
    end
endmodule
