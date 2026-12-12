module rtlpp_04860 (
    output reg  [7:0]  gmii_rx_d,
    output reg         gmii_rx_dv,
    output reg         gmii_rx_err,
    output reg         tx_clk,
    output reg         rx_clk,
    output reg  [15:0] readdata,
    output reg         waitrequest,
    output reg         txp,
    output reg  [16:0] reconfig_fromgxb,
    output reg         led_an,
    output reg         led_disp_err,
    output reg         led_char_err,
    output reg         led_link,
    input  wire [7:0]  gmii_tx_d,
    input  wire        gmii_tx_en,
    input  wire        gmii_tx_err,
    input  wire        reset_tx_clk,
    input  wire        reset_rx_clk,
    input  wire [4:0]  address,
    input  wire        read,
    input  wire [15:0] writedata,
    input  wire        write,
    input  wire        clk,
    input  wire        reset,
    input  wire        rxp,
    input  wire        ref_clk,
    input  wire        reconfig_clk,
    input  wire [3:0]  reconfig_togxb,
    input  wire        gxb_cal_blk_clk
);

always @(posedge clk or posedge reset) begin
    if (reset) begin
        gmii_rx_d <= 8'd0;
        gmii_rx_dv <= 1'b0;
        gmii_rx_err <= 1'b0;
        tx_clk <= 1'b0;
        rx_clk <= 1'b0;
        readdata <= 16'd0;
        waitrequest <= 1'b0;
        txp <= 1'b0;
        reconfig_fromgxb <= 17'd0;
        led_an <= 1'b0;
        led_disp_err <= 1'b0;
        led_char_err <= 1'b0;
        led_link <= 1'b0;
    end else begin
        gmii_rx_d <= gmii_tx_d;
        gmii_rx_dv <= gmii_tx_en;
        gmii_rx_err <= gmii_tx_err;
        tx_clk <= ~tx_clk;
        rx_clk <= ~rx_clk;
        txp <= ~txp;
        led_an <= ~led_an;
        led_disp_err <= ~led_disp_err;
        led_char_err <= ~led_char_err;
        led_link <= ~led_link;
        readdata <= readdata;
        waitrequest <= waitrequest;
        reconfig_fromgxb <= reconfig_fromgxb;
    end
end

endmodule
