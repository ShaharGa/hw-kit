module origen_050136 #(
    parameter W = 4,
    parameter B = 8
) (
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
    reg [W-1:0] wptr, rptr;
    wire [W-1:0] wptr_n = wptr + 1'b1;
    wire [W-1:0] rptr_n = rptr + 1'b1;

    always @(posedge clk) begin
        if (wr && !full) mem[wptr] <= wr_data;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wptr <= 0; rptr <= 0; full <= 1'b0; empty <= 1'b1;
        end else begin
            if (wr && !full) begin
                wptr <= wptr_n;
                empty <= 1'b0;
            end
            if (rd && !empty) begin
                rptr <= rptr_n;
                full <= 1'b0;
            end
            if (wr && !rd && !full)
                full <= (wptr_n == rptr);
            else if (rd && !wr && !empty)
                empty <= (rptr_n == wptr);
        end
    end

    assign rd_data = empty ? {B{1'b0}} : mem[rptr];
endmodule
