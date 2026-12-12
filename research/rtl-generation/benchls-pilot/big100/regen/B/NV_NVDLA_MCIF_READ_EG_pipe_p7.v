module NV_NVDLA_MCIF_READ_EG_pipe_p7 (
  input nvdla_core_clk, input nvdla_core_rstn,
  input [513:0] dma5_pd, input dma5_vld, output reg dma5_rdy,
  output [513:0] mcif2sdp_b_rd_rsp_pd, output mcif2sdp_b_rd_rsp_valid,
  input mcif2sdp_b_rd_rsp_ready
);
  reg skid_valid, ready_flop, pipe_valid;
  reg [513:0] skid_data, pipe_data;
  wire bc = mcif2sdp_b_rd_rsp_ready | ~pipe_valid;
  wire catch = dma5_vld & ready_flop & ~bc;
  wire skid_ready = skid_valid ? bc : ~catch;
  wire sp_valid = ready_flop ? dma5_vld : skid_valid;
  wire [513:0] sp_data = ready_flop ? dma5_pd : skid_data;
  always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
      skid_valid <= 1'b0; ready_flop <= 1'b1; dma5_rdy <= 1'b1; pipe_valid <= 1'b0;
    end else begin
      skid_valid <= skid_valid ? ~bc : catch;
      ready_flop <= skid_ready; dma5_rdy <= skid_ready;
      pipe_valid <= bc ? sp_valid : 1'b1;
    end
  end
  always @(posedge nvdla_core_clk) begin
    if (catch) skid_data <= dma5_pd;
    if (bc & sp_valid) pipe_data <= sp_data;
  end
  assign mcif2sdp_b_rd_rsp_pd = pipe_data;
  assign mcif2sdp_b_rd_rsp_valid = pipe_valid;
endmodule
