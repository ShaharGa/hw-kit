module NV_NVDLA_CVIF_READ_EG_pipe_p4 (
    input  wire          nvdla_core_clk,
    input  wire          nvdla_core_rstn,
    input  wire [514-1:0] dma2_pd,
    input  wire          dma2_vld,
    output wire          dma2_rdy,
    output wire [514-1:0] cvif2pdp_rd_rsp_pd,
    output wire          cvif2pdp_rd_rsp_valid,
    input  wire          cvif2pdp_rd_rsp_ready
);
    reg sv, srf, r, pv;
    reg [514-1:0] sd, pd;
    wire bc = cvif2pdp_rd_rsp_ready | ~pv;
    wire catch = dma2_vld & srf & ~bc;
    wire sready = sv ? bc : ~catch;
    wire spv = srf ? dma2_vld : sv;
    wire [514-1:0] spd = srf ? dma2_pd : sd;
    assign dma2_rdy = r;
    assign cvif2pdp_rd_rsp_pd = pd;
    assign cvif2pdp_rd_rsp_valid = pv;
    always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
        if (!nvdla_core_rstn) begin
            sv <= 1'b0; srf <= 1'b1; r <= 1'b1; pv <= 1'b0;
        end else begin
            sv <= sv ? ~bc : catch;
            srf <= sready;
            r <= sready;
            pv <= bc ? spv : 1'b1;
        end
    end
    always @(posedge nvdla_core_clk) begin
        if (catch) sd <= dma2_pd;
        if (bc & spv) pd <= spd;
    end
endmodule
