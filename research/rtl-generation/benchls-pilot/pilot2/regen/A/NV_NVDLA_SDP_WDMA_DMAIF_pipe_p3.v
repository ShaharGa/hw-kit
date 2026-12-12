module NV_NVDLA_SDP_WDMA_DMAIF_pipe_p3 (
  input  wire         nvdla_core_clk,
  input  wire         nvdla_core_rstn,
  input  wire [514:0] mc_int_wr_req_pd_d0,
  input  wire         mc_int_wr_req_valid_d0,
  input  wire         mc_int_wr_req_ready_d1,
  output wire [514:0] mc_int_wr_req_pd_d1,
  output wire         mc_int_wr_req_valid_d1,
  output reg          mc_int_wr_req_ready_d0
);
  reg          s_valid, s_ready, p_valid;
  reg [514:0]  s_data, p_data;
  wire bc_ready = mc_int_wr_req_ready_d1 | ~p_valid;
  wire catch    = mc_int_wr_req_valid_d0 & s_ready & ~bc_ready;
  wire nrdy     = s_valid ? bc_ready : ~catch;
  wire         v1 = s_ready ? mc_int_wr_req_valid_d0 : s_valid;
  wire [514:0] d1 = s_ready ? mc_int_wr_req_pd_d0 : s_data;
  assign mc_int_wr_req_valid_d1 = p_valid;
  assign mc_int_wr_req_pd_d1    = p_data;
  always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
      s_valid <= 1'b0; s_ready <= 1'b1; mc_int_wr_req_ready_d0 <= 1'b1; p_valid <= 1'b0;
    end else begin
      s_valid <= s_valid ? ~bc_ready : catch;
      s_ready <= nrdy;
      mc_int_wr_req_ready_d0 <= nrdy;
      p_valid <= bc_ready ? v1 : 1'b1;
    end
  end
  always @(posedge nvdla_core_clk) begin
    if (catch) s_data <= mc_int_wr_req_pd_d0;
    if (bc_ready & v1) p_data <= d1;
  end
endmodule
