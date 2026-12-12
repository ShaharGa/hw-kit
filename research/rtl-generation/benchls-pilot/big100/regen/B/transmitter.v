module transmitter (
    input  wire       clk,
    input  wire [7:0] pc_t,
    input  wire       fifo_status,
    output reg        tx,
    output reg        dma_txend
);

reg [1:0] mode;
reg txrdy;
reg [7:0] thr;
reg [9:0] tsr;
integer cnt, idx;

wire tbit = (tsr >> idx) & 1'b1;

always @(posedge clk) begin
    if (fifo_status) begin
        thr <= pc_t;
        case (mode)
        2'd0: begin
            tx <= 1'b1; txrdy <= 1'b1; cnt <= 0; dma_txend <= 1'b1; idx <= 0;
            if (txrdy) begin
                tsr <= {1'b1, thr, 1'b0};
                mode <= 2'd1;
            end
        end
        2'd1: begin
            txrdy <= 1'b0;
            tx <= tbit;
            if (cnt <= 867) begin
                cnt <= cnt + 1; dma_txend <= 1'b0;
            end else begin
                cnt <= 0; idx <= idx + 1; mode <= 2'd2;
            end
        end
        2'd2: begin
            tx <= tbit;
            if (cnt <= 867) cnt <= cnt + 1;
            else if (idx < 8) begin cnt <= 0; idx <= idx + 1; end
            else begin cnt <= 0; idx <= 9; mode <= 2'd3; end
        end
        default: begin
            tx <= tbit;
            if (cnt <= 867) cnt <= cnt + 1;
            else begin cnt <= 0; dma_txend <= 1'b1; mode <= 2'd0; end
        end
        endcase
    end
end

endmodule
