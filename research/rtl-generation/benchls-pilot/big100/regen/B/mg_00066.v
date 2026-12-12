module mg_00066 (
    input  wire       clk,
    input  wire       rx,
    output wire       tx,
    output wire [7:0] data_o,
    output wire       ack_o,
    input  wire [7:0] data_i,
    input  wire       ack_i,
    output wire       pop_o
);
    reg [10:0] bd;
    reg [3:0] br;
    reg tb;
    reg [1:0] h;
    reg [4:0] rc, pc;
    reg [7:0] rxbuf;
    reg [3:0] fc;
    reg pop;
    reg [3:0] tfc;
    reg [10:0] txbuf;

    wire t16 = (bd == 11'd0);
    wire pos = (h == 2'b01);
    wire neg = (h == 2'b10);
    wire nb = (rc == 5'd17) | pos | neg;
    wire cur = (pc > 5'd8);

    assign tx = txbuf[0];
    assign data_o = rxbuf;
    assign ack_o = pop;
    assign pop_o = (tfc > 4'd9);

    always @(posedge clk) begin
        bd <= t16 ? 11'd325 : bd - 11'd1;
        tb <= t16 & (br == 4'd0);
        if (t16) br <= br + 4'd1;
        if (nb) begin
            rc <= 5'd0; pc <= 5'd0;
        end else if (t16) begin
            rc <= rc + 5'd1;
            if (h[0]) pc <= pc + 5'd1;
        end
        h <= {h[0], rx};
        pop <= nb & (fc == 4'd8);
        if (nb) begin
            rxbuf <= {cur, rxbuf[7:1]};
            if (fc > 4'd8) begin
                if (neg) fc <= 4'd0;
            end else fc <= fc + 4'd1;
        end
        if (ack_i) begin
            tfc <= 4'd0;
            txbuf <= {1'b1, data_i, 1'b0, 1'b1};
        end else if (tb) begin
            tfc <= tfc + 4'd1;
            txbuf <= {2'b01, txbuf[9:1]};
        end
    end
endmodule
