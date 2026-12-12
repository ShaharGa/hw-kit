module origen_050136 #(
    parameter W = 4,
    parameter B = 8
)(
    input  wire         clk,
    input  wire         rst_n,
    input  wire         wr,
    input  wire         rd,
    input  wire [B-1:0] wr_data,
    output wire [B-1:0] rd_data,
    output reg          full,
    output reg          empty
);
    reg [B-1:0] mem [0:(1<<W)-1];
    reg [W-1:0] r, w;
    wire [W-1:0] w1 = w + 1'b1;
    wire [W-1:0] r1 = r + 1'b1;
    assign rd_data = empty ? {B{1'b0}} : mem[r];
    always @(posedge clk) begin
        if (wr & ~full) mem[w] <= wr_data;
    end
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            r <= 0; w <= 0; full <= 1'b0; empty <= 1'b1;
        end else begin
            if (wr & ~full) begin w <= w1; empty <= 1'b0; end
            if (rd & ~empty) begin r <= r1; full <= 1'b0; end
            if (wr & ~rd & ~full) full <= (w1 == r);
            else if (~wr & rd & ~empty) empty <= (r1 == w);
        end
    end
endmodule
