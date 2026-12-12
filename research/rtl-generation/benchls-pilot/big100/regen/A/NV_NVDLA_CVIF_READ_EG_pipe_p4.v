module NV_NVDLA_CVIF_READ_EG_pipe_p4 (
    input  wire         nvdla_core_clk,
    input  wire         nvdla_core_rstn,
    input  wire [513:0] dma2_pd,
    input  wire         dma2_vld,
    output reg          dma2_rdy,
    output wire [513:0] cvif2pdp_rd_rsp_pd,
    output wire         cvif2pdp_rd_rsp_valid,
    input  wire         cvif2pdp_rd_rsp_ready
);
    reg skid_valid, skid_ready, pipe_valid;
    reg [513:0] skid_data, pipe_data;
    wire pipe_accept = cvif2pdp_rd_rsp_ready | ~pipe_valid;
    wire skid_catch = dma2_vld & skid_ready & ~pipe_accept;
    wire next_ready = skid_valid ? pipe_accept : ~skid_catch;
    wire iv = skid_ready ? dma2_vld : skid_valid;
    wire [513:0] id = skid_ready ? dma2_pd : skid_data;

    always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
        if (!nvdla_core_rstn) begin
            skid_valid <= 1'b0; skid_ready <= 1'b1; dma2_rdy <= 1'b1; pipe_valid <= 1'b0;
        end else begin
            skid_valid <= skid_valid ? ~pipe_accept : skid_catch;
            skid_ready <= next_ready;
            dma2_rdy <= next_ready;
            pipe_valid <= pipe_accept ? iv : 1'b1;
        end
    end
    always @(posedge nvdla_core_clk) begin
        if (skid_catch) skid_data <= dma2_pd;
        if (pipe_accept & iv) pipe_data <= id;
    end
    assign cvif2pdp_rd_rsp_valid = pipe_valid;
    assign cvif2pdp_rd_rsp_pd = pipe_data;
endmodule
