module NV_NVDLA_MCIF_READ_EG_pipe_p3 (
  input              nvdla_core_clk,
  input              nvdla_core_rstn,
  input      [513:0] dma1_pd,
  input              dma1_vld,
  output reg         dma1_rdy,
  output     [513:0] mcif2sdp_rd_rsp_pd,
  output             mcif2sdp_rd_rsp_valid,
  input              mcif2sdp_rd_rsp_ready
);
  reg sv, srf, pv;
  reg [513:0] sd, pd;
  wire bc = mcif2sdp_rd_rsp_ready | ~pv;
  wire catch = dma1_vld & srf & ~bc;
  wire sr = sv ? bc : ~catch;
  wire spv = srf ? dma1_vld : sv;
  wire [513:0] spd = srf ? dma1_pd : sd;
  assign mcif2sdp_rd_rsp_pd = pd;
  assign mcif2sdp_rd_rsp_valid = pv;

  always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
      sv <= 1'b0; srf <= 1'b1; dma1_rdy <= 1'b1; pv <= 1'b0;
    end else begin
      sv <= sv ? ~bc : catch;
      srf <= sr;
      dma1_rdy <= sr;
      pv <= bc ? spv : 1'b1;
    end
  end
  always @(posedge nvdla_core_clk) begin
    if (catch) sd <= dma1_pd;
    if (bc & spv) pd <= spd;
  end
endmodule
