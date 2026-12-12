module FP_SUM_BLOCK_pipe_p7 (
    input  wire          nvdla_core_clk,
    input  wire          nvdla_core_rstn,
    input  wire [96-1:0] stage1_pipe_in_pd_d2,
    input  wire          stage1_pipe_in_vld_d2,
    output wire          stage1_pipe_in_rdy_d2,
    output wire [96-1:0] stage1_pipe_in_pd_d3,
    output wire          stage1_pipe_in_vld_d3,
    input  wire          stage1_pipe_in_rdy_d3
);
    reg v;
    reg [96-1:0] d;
    wire bc = stage1_pipe_in_rdy_d3 | ~v;
    assign stage1_pipe_in_rdy_d2 = bc;
    assign stage1_pipe_in_pd_d3 = d;
    assign stage1_pipe_in_vld_d3 = v;
    always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
        if (!nvdla_core_rstn) v <= 1'b0;
        else v <= bc ? stage1_pipe_in_vld_d2 : 1'b1;
    end
    always @(posedge nvdla_core_clk) begin
        if (bc & stage1_pipe_in_vld_d2) d <= stage1_pipe_in_pd_d2;
    end
endmodule
