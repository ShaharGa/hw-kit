module transmitter (
    input  wire [7:0] pc_t,
    input  wire       clk,
    input  wire       fifo_status,
    output reg        tx,
    output reg        dma_txend
);

reg [1:0] mode = 2'd0;
reg [7:0] thr;
reg [9:0] tsr;
reg txrdy;
integer index;
integer clk_count;

always @(posedge clk) begin
    if (fifo_status) begin
        thr <= pc_t;
        case (mode)
            2'd0: begin
                tx <= 1'b1;
                txrdy <= 1'b1;
                dma_txend <= 1'b1;
                clk_count <= 0;
                index <= 0;
                if (txrdy == 1'b1) begin
                    tsr <= {1'b1, thr, 1'b0};
                    mode <= 2'd1;
                end
            end
            2'd1: begin
                tx <= tsr[index];
                txrdy <= 1'b0;
                if (clk_count <= 867) begin
                    clk_count <= clk_count + 1;
                    dma_txend <= 1'b0;
                end else begin
                    clk_count <= 0;
                    index <= index + 1;
                    mode <= 2'd2;
                end
            end
            2'd2: begin
                tx <= tsr[index];
                if (clk_count <= 867) begin
                    clk_count <= clk_count + 1;
                end else begin
                    clk_count <= 0;
                    if (index < 8) index <= index + 1;
                    else begin
                        index <= 9;
                        mode <= 2'd3;
                    end
                end
            end
            2'd3: begin
                tx <= tsr[index];
                if (clk_count <= 867) begin
                    clk_count <= clk_count + 1;
                end else begin
                    clk_count <= 0;
                    dma_txend <= 1'b1;
                    mode <= 2'd0;
                end
            end
        endcase
    end
end

endmodule
