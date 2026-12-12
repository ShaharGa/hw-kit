module rtlpp_00577 #(
    parameter CLOCK_DIVIDE = 651
) (
    input  wire       clk,
    input  wire       rst,
    input  wire       rx,
    output wire       tx,
    input  wire       transmit,
    input  wire [7:0] tx_byte,
    output wire       received,
    output wire [7:0] rx_byte,
    output wire       is_receiving,
    output wire       is_transmitting,
    output wire       recv_error
);
    localparam RX_IDLE = 3'd0, RX_CHECK_START = 3'd1, RX_READ_BITS = 3'd2,
               RX_CHECK_STOP = 3'd3, RX_DELAY_RESTART = 3'd4, RX_ERROR = 3'd5,
               RX_RECEIVED = 3'd6;
    localparam TX_IDLE = 2'd0, TX_SENDING = 2'd1, TX_DELAY_RESTART = 2'd2;

    reg [10:0] rx_div, tx_div;
    reg        rx_s;
    reg [2:0]  rstate;
    reg [5:0]  rx_cd;
    reg [3:0]  rx_bits;
    reg [7:0]  rx_data;
    reg        tx_out;
    reg [1:0]  tstate;
    reg [5:0]  tx_cd;
    reg [3:0]  tx_bits;
    reg [7:0]  tx_data;

    assign tx = tx_out;
    assign rx_byte = rx_data;
    assign received = (rstate == RX_RECEIVED);
    assign recv_error = (rstate == RX_ERROR);
    assign is_receiving = (rstate != RX_IDLE);
    assign is_transmitting = (tstate != TX_IDLE);

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            rx_div <= 11'd651; tx_div <= 11'd651;
            rx_s <= 1'b0; rstate <= RX_IDLE;
            rx_cd <= 6'd0; rx_bits <= 4'd0; rx_data <= 8'd0;
            tx_out <= 1'b1; tstate <= TX_IDLE;
            tx_cd <= 6'd0; tx_bits <= 4'd0; tx_data <= 8'd0;
        end else begin
            rx_s <= rx;
            if (rx_div == 11'd0) begin
                rx_div <= 11'd651;
                if (rx_cd > 6'd0) rx_cd <= rx_cd - 6'd1;
            end else rx_div <= rx_div - 11'd1;
            if (tx_div == 11'd0) begin
                tx_div <= 11'd651;
                if (tx_cd > 6'd0) tx_cd <= tx_cd - 6'd1;
            end else tx_div <= tx_div - 11'd1;

            case (rstate)
                RX_IDLE: if (!rx_s) begin
                    rx_div <= 11'd651; rx_cd <= 6'd8; rstate <= RX_CHECK_START;
                end
                RX_CHECK_START: if (rx_cd == 6'd0) begin
                    if (!rx_s) begin
                        rx_cd <= 6'd16; rx_bits <= 4'd8; rstate <= RX_READ_BITS;
                    end else rstate <= RX_ERROR;
                end
                RX_READ_BITS: if (rx_cd == 6'd0) begin
                    rx_data <= {rx_s, rx_data[7:1]};
                    rx_cd <= 6'd16;
                    rx_bits <= rx_bits - 4'd1;
                    if (rx_bits == 4'd0) rstate <= RX_CHECK_STOP;
                end
                RX_CHECK_STOP: if (rx_cd == 6'd0) begin
                    rstate <= rx_s ? RX_RECEIVED : RX_ERROR;
                end
                RX_DELAY_RESTART: if (rx_cd == 6'd0) rstate <= RX_IDLE;
                RX_ERROR: begin rx_cd <= 6'd32; rstate <= RX_DELAY_RESTART; end
                RX_RECEIVED: rstate <= RX_IDLE;
                default: rstate <= RX_IDLE;
            endcase

            case (tstate)
                TX_IDLE: if (transmit) begin
                    tx_data <= tx_byte; tx_div <= 11'd651; tx_cd <= 6'd16;
                    tx_out <= 1'b0; tx_bits <= 4'd8; tstate <= TX_SENDING;
                end
                TX_SENDING: if (tx_cd == 6'd0) begin
                    if (tx_bits > 4'd0) begin
                        tx_bits <= tx_bits - 4'd1;
                        tx_out <= tx_data[0];
                        tx_data <= {1'b0, tx_data[7:1]};
                        tx_cd <= 6'd16;
                    end else begin
                        tx_out <= 1'b1; tx_cd <= 6'd32; tstate <= TX_DELAY_RESTART;
                    end
                end
                TX_DELAY_RESTART: if (tx_cd == 6'd0) tstate <= TX_IDLE;
                default: tstate <= TX_IDLE;
            endcase
        end
    end
endmodule
