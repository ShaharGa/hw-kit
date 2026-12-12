module rtlpp_00577 #(
    parameter CLOCK_DIVIDE = 651
)(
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
    reg [10:0] rx_div, tx_div;
    reg rx_ff;
    reg [2:0] rs;
    reg [5:0] rx_cd, tx_cd;
    reg [3:0] rx_bits, tx_bits;
    reg [7:0] rx_data, tx_data;
    reg tx_out;
    reg [1:0] ts;

    assign tx = tx_out;
    assign received = (rs == 3'd6);
    assign rx_byte = rx_data;
    assign is_receiving = (rs != 3'd0);
    assign is_transmitting = (ts != 2'd0);
    assign recv_error = (rs == 3'd5);

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            rx_div <= CLOCK_DIVIDE; tx_div <= CLOCK_DIVIDE;
            rx_ff <= 1'b0; rs <= 3'd0; rx_cd <= 6'd0; rx_bits <= 4'd0; rx_data <= 8'd0;
            tx_out <= 1'b1; ts <= 2'd0; tx_cd <= 6'd0; tx_bits <= 4'd0; tx_data <= 8'd0;
        end else begin
            rx_ff <= rx;
            if (rx_div == 11'd0) begin
                rx_div <= CLOCK_DIVIDE;
                if (rx_cd != 6'd0) rx_cd <= rx_cd - 6'd1;
            end else rx_div <= rx_div - 11'd1;
            if (tx_div == 11'd0) begin
                tx_div <= CLOCK_DIVIDE;
                if (tx_cd != 6'd0) tx_cd <= tx_cd - 6'd1;
            end else tx_div <= tx_div - 11'd1;

            case (rs)
                3'd0: if (!rx_ff) begin rx_div <= CLOCK_DIVIDE; rx_cd <= 6'd8; rs <= 3'd1; end
                3'd1: if (rx_cd == 6'd0) begin
                          if (!rx_ff) begin rx_cd <= 6'd16; rx_bits <= 4'd8; rs <= 3'd2; end
                          else rs <= 3'd5;
                      end
                3'd2: if (rx_cd == 6'd0) begin
                          rx_data <= {rx_ff, rx_data[7:1]};
                          rx_cd <= 6'd16;
                          rs <= (rx_bits != 4'd0) ? 3'd2 : 3'd3;
                          rx_bits <= rx_bits - 4'd1;
                      end
                3'd3: if (rx_cd == 6'd0) rs <= rx_ff ? 3'd6 : 3'd5;
                3'd4: rs <= (rx_cd != 6'd0) ? 3'd4 : 3'd0;
                3'd5: begin rx_cd <= 6'd32; rs <= 3'd4; end
                default: rs <= 3'd0;
            endcase

            case (ts)
                2'd0: if (transmit) begin
                          tx_data <= tx_byte; tx_div <= CLOCK_DIVIDE; tx_cd <= 6'd16;
                          tx_out <= 1'b0; tx_bits <= 4'd8; ts <= 2'd1;
                      end
                2'd1: if (tx_cd == 6'd0) begin
                          if (tx_bits != 4'd0) begin
                              tx_bits <= tx_bits - 4'd1; tx_out <= tx_data[0];
                              tx_data <= {1'b0, tx_data[7:1]}; tx_cd <= 6'd16;
                          end else begin
                              tx_out <= 1'b1; tx_cd <= 6'd32; ts <= 2'd2;
                          end
                      end
                2'd2: ts <= (tx_cd != 6'd0) ? 2'd2 : 2'd0;
                default: ts <= 2'd0;
            endcase
        end
    end
endmodule
