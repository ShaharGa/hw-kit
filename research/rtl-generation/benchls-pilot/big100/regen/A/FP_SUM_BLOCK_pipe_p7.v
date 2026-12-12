module FP_SUM_BLOCK_pipe_p7 (
    input  wire        nvdla_core_clk,
    input  wire        nvdla_core_rstn,
    input  wire [95:0] stage1_pipe_in_pd_d2,
    input  wire        stage1_pipe_in_vld_d2,
    output wire        stage1_pipe_in_rdy_d2,
    output wire [95:0] stage1_pipe_in_pd_d3,
    output wire        stage1_pipe_in_vld_d3,
    input  wire        stage1_pipe_in_rdy_d3
);
    reg vld;
    reg [95:0] data;
    wire accept = stage1_pipe_in_rdy_d3 | ~vld;
    assign stage1_pipe_in_rdy_d2 = accept;
    always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
        if (!nvdla_core_rstn) vld <= 1'b0;
        else vld <= accept ? stage1_pipe_in_vld_d2 : 1'b1;
    end
    always @(posedge nvdla_core_clk) begin
        if (accept & stage1_pipe_in_vld_d2) data <= stage1_pipe_in_pd_d2;
    end
    assign stage1_pipe_in_vld_d3 = vld;
    assign stage1_pipe_in_pd_d3 = data;
endmodule
