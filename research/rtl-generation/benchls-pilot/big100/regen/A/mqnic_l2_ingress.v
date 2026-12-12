module mqnic_l2_ingress #(
    parameter PFC_ENABLE = 0,
    parameter LFC_ENABLE = PFC_ENABLE,
    parameter MAC_CTRL_ENABLE = 0,
    parameter AXIS_DATA_WIDTH = 256,
    parameter AXIS_KEEP_WIDTH = AXIS_DATA_WIDTH/8,
    parameter AXIS_USER_WIDTH = 1,
    parameter AXIS_USE_READY = 0
) (
    input  wire                       clk,
    input  wire                       rst,
    input  wire [AXIS_DATA_WIDTH-1:0] s_axis_tdata,
    input  wire [AXIS_KEEP_WIDTH-1:0] s_axis_tkeep,
    input  wire                       s_axis_tvalid,
    output wire                       s_axis_tready,
    input  wire                       s_axis_tlast,
    input  wire [AXIS_USER_WIDTH-1:0] s_axis_tuser,
    output wire [AXIS_DATA_WIDTH-1:0] m_axis_tdata,
    output wire [AXIS_KEEP_WIDTH-1:0] m_axis_tkeep,
    output wire                       m_axis_tvalid,
    input  wire                       m_axis_tready,
    output wire                       m_axis_tlast,
    output wire [AXIS_USER_WIDTH-1:0] m_axis_tuser,
    input  wire                       rx_lfc_en,
    output wire                       rx_lfc_req,
    input  wire                       rx_lfc_ack,
    input  wire [7:0]                 rx_pfc_en,
    output wire [7:0]                 rx_pfc_req,
    input  wire [7:0]                 rx_pfc_ack,
    input  wire [9:0]                 rx_fc_quanta_step,
    input  wire                       rx_fc_quanta_clk_en
);

assign m_axis_tdata = s_axis_tdata;
assign m_axis_tkeep = s_axis_tkeep;
assign m_axis_tvalid = s_axis_tvalid;
assign s_axis_tready = m_axis_tready;
assign m_axis_tlast = s_axis_tlast;
assign m_axis_tuser = s_axis_tuser;
assign rx_lfc_req = 1'b0;
assign rx_pfc_req = 8'd0;

endmodule
