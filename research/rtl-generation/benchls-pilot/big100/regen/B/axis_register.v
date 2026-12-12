module axis_register #(
    parameter DATA_WIDTH = 8,
    parameter KEEP_ENABLE = 0,
    parameter KEEP_WIDTH = 1,
    parameter LAST_ENABLE = 1,
    parameter ID_ENABLE = 0,
    parameter ID_WIDTH = 8,
    parameter DEST_ENABLE = 0,
    parameter DEST_WIDTH = 8,
    parameter USER_ENABLE = 1,
    parameter USER_WIDTH = 1,
    parameter REG_TYPE = 2
)(
    input  wire                  clk,
    input  wire                  rst,
    input  wire [DATA_WIDTH-1:0] s_axis_tdata,
    input  wire [KEEP_WIDTH-1:0] s_axis_tkeep,
    input  wire                  s_axis_tvalid,
    output wire                  s_axis_tready,
    input  wire                  s_axis_tlast,
    input  wire [ID_WIDTH-1:0]   s_axis_tid,
    input  wire [DEST_WIDTH-1:0] s_axis_tdest,
    input  wire [USER_WIDTH-1:0] s_axis_tuser,
    output wire [DATA_WIDTH-1:0] m_axis_tdata,
    output wire [KEEP_WIDTH-1:0] m_axis_tkeep,
    output wire                  m_axis_tvalid,
    input  wire                  m_axis_tready,
    output wire                  m_axis_tlast,
    output wire [ID_WIDTH-1:0]   m_axis_tid,
    output wire [DEST_WIDTH-1:0] m_axis_tdest,
    output wire [USER_WIDTH-1:0] m_axis_tuser
);
    reg rdy = 1'b0, mv = 1'b0, tv = 1'b0;
    reg [DATA_WIDTH-1:0] m_data = 0, t_data = 0;
    reg m_last = 1'b0, t_last = 1'b0;
    reg [USER_WIDTH-1:0] m_user = 0, t_user = 0;

    wire early = m_axis_tready | (~tv & (~mv | ~s_axis_tvalid));

    assign s_axis_tready = rdy;
    assign m_axis_tdata  = m_data;
    assign m_axis_tkeep  = {KEEP_WIDTH{1'b1}};
    assign m_axis_tvalid = mv;
    assign m_axis_tlast  = m_last;
    assign m_axis_tid    = {ID_WIDTH{1'b0}};
    assign m_axis_tdest  = {DEST_WIDTH{1'b0}};
    assign m_axis_tuser  = m_user;

    reg mv_n, tv_n;
    always @(posedge clk) begin
        mv_n = mv;
        tv_n = tv;
        if (rdy) begin
            if (m_axis_tready | ~mv) begin
                mv_n = s_axis_tvalid;
                m_data <= s_axis_tdata; m_last <= s_axis_tlast; m_user <= s_axis_tuser;
            end else begin
                tv_n = s_axis_tvalid;
                t_data <= s_axis_tdata; t_last <= s_axis_tlast; t_user <= s_axis_tuser;
            end
        end else if (m_axis_tready) begin
            mv_n = tv;
            tv_n = 1'b0;
            m_data <= t_data; m_last <= t_last; m_user <= t_user;
        end
        if (rst) begin
            rdy <= 1'b0; mv <= 1'b0; tv <= 1'b0;
        end else begin
            rdy <= early; mv <= mv_n; tv <= tv_n;
        end
    end
endmodule
