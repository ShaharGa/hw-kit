module axis_register #(
    parameter DATA_WIDTH = 8,
    parameter KEEP_ENABLE = (DATA_WIDTH>8),
    parameter KEEP_WIDTH = (DATA_WIDTH/8),
    parameter LAST_ENABLE = 1,
    parameter ID_ENABLE = 0,
    parameter ID_WIDTH = 8,
    parameter DEST_ENABLE = 0,
    parameter DEST_WIDTH = 8,
    parameter USER_ENABLE = 1,
    parameter USER_WIDTH = 1,
    parameter REG_TYPE = 2
) (
    input  wire clk,
    input  wire rst,
    input  wire [7:0] s_axis_tdata,
    input  wire [0:0] s_axis_tkeep,
    input  wire s_axis_tvalid,
    output wire s_axis_tready,
    input  wire s_axis_tlast,
    input  wire [7:0] s_axis_tid,
    input  wire [7:0] s_axis_tdest,
    input  wire [0:0] s_axis_tuser,
    output wire [7:0] m_axis_tdata,
    output wire [0:0] m_axis_tkeep,
    output wire m_axis_tvalid,
    input  wire m_axis_tready,
    output wire m_axis_tlast,
    output wire [7:0] m_axis_tid,
    output wire [7:0] m_axis_tdest,
    output wire [0:0] m_axis_tuser
);
    reg s_rdy = 1'b0;
    reg m_v = 1'b0, m_v_n;
    reg t_v = 1'b0, t_v_n;
    reg [7:0] m_d = 0, t_d = 0;
    reg m_k = 0, t_k = 0;
    reg m_l = 0, t_l = 0;
    reg [7:0] m_i = 0, t_i = 0, m_de = 0, t_de = 0;
    reg m_u = 0, t_u = 0;
    reg in2out, in2tmp, tmp2out;
    wire early = m_axis_tready | (~t_v & (~m_v | ~s_axis_tvalid));

    assign s_axis_tready = s_rdy;
    assign m_axis_tvalid = m_v;
    assign m_axis_tdata = m_d;
    assign m_axis_tkeep = 1'b1;
    assign m_axis_tlast = m_l;
    assign m_axis_tid = 8'd0;
    assign m_axis_tdest = 8'd0;
    assign m_axis_tuser = m_u;

    always @* begin
        m_v_n = m_v; t_v_n = t_v;
        in2out = 0; in2tmp = 0; tmp2out = 0;
        if (s_rdy) begin
            if (m_axis_tready | ~m_v) begin
                m_v_n = s_axis_tvalid; in2out = 1;
            end else begin
                t_v_n = s_axis_tvalid; in2tmp = 1;
            end
        end else if (m_axis_tready) begin
            m_v_n = t_v; t_v_n = 1'b0; tmp2out = 1;
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            s_rdy <= 0; m_v <= 0; t_v <= 0;
        end else begin
            s_rdy <= early; m_v <= m_v_n; t_v <= t_v_n;
        end
        if (in2out) begin
            m_d <= s_axis_tdata; m_k <= s_axis_tkeep; m_l <= s_axis_tlast;
            m_i <= s_axis_tid; m_de <= s_axis_tdest; m_u <= s_axis_tuser;
        end else if (tmp2out) begin
            m_d <= t_d; m_k <= t_k; m_l <= t_l; m_i <= t_i; m_de <= t_de; m_u <= t_u;
        end
        if (in2tmp) begin
            t_d <= s_axis_tdata; t_k <= s_axis_tkeep; t_l <= s_axis_tlast;
            t_i <= s_axis_tid; t_de <= s_axis_tdest; t_u <= s_axis_tuser;
        end
    end
endmodule
