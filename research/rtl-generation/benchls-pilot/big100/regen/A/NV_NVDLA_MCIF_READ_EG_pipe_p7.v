module NV_NVDLA_MCIF_READ_EG_pipe_p7 (
  input nvdla_core_clk, input nvdla_core_rstn, input [513:0] dma5_pd, input dma5_vld,
  input mcif2sdp_b_rd_rsp_ready, output reg dma5_rdy, output [513:0] mcif2sdp_b_rd_rsp_pd,
  output mcif2sdp_b_rd_rsp_valid
);
  reg skid_valid, skid_ready_flop, pipe_valid;
  reg [513:0] skid_data, pipe_data;
  wire pipe_ready_bc = mcif2sdp_b_rd_rsp_ready | ~pipe_valid;
  wire skid_catch = dma5_vld & skid_ready_flop & ~pipe_ready_bc;
  wire skid_ready = skid_valid ? pipe_ready_bc : ~skid_catch;
  wire skid_out_valid = skid_ready_flop ? dma5_vld : skid_valid;
  wire [513:0] skid_out_data = skid_ready_flop ? dma5_pd : skid_data;
  always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
      skid_valid <= 1'b0; skid_ready_flop <= 1'b1; dma5_rdy <= 1'b1; pipe_valid <= 1'b0;
    end else begin
      skid_valid <= skid_valid ? ~pipe_ready_bc : skid_catch;
      skid_ready_flop <= skid_ready; dma5_rdy <= skid_ready;
      pipe_valid <= pipe_ready_bc ? skid_out_valid : 1'b1;
    end
  end
  always @(posedge nvdla_core_clk) begin
    if (skid_catch) skid_data <= dma5_pd;
    if (pipe_ready_bc & skid_out_valid) pipe_data <= skid_out_data;
  end
  assign mcif2sdp_b_rd_rsp_valid = pipe_valid;
  assign mcif2sdp_b_rd_rsp_pd = pipe_data;
endmodule
