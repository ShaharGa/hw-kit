module NV_NVDLA_SDP_WDMA_DMAIF_pipe_p3 (
  input              nvdla_core_clk,
  input              nvdla_core_rstn,
  input              mc_int_wr_req_valid_d0,
  input      [514:0] mc_int_wr_req_pd_d0,
  output             mc_int_wr_req_ready_d0,
  output             mc_int_wr_req_valid_d1,
  output     [514:0] mc_int_wr_req_pd_d1,
  input              mc_int_wr_req_ready_d1
);
  reg         SV, SRF, RD, PV;
  reg [514:0] SD, PD;
  wire bc     = mc_int_wr_req_ready_d1 | ~PV;
  wire catch_ = mc_int_wr_req_valid_d0 & SRF & ~bc;
  wire sready = SV ? bc : ~catch_;
  wire spv    = SRF ? mc_int_wr_req_valid_d0 : SV;
  wire [514:0] spd = SRF ? mc_int_wr_req_pd_d0 : SD;
  assign mc_int_wr_req_ready_d0 = RD;
  assign mc_int_wr_req_valid_d1 = PV;
  assign mc_int_wr_req_pd_d1    = PD;
  always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
      SV <= 1'b0; SRF <= 1'b1; RD <= 1'b1; PV <= 1'b0;
    end else begin
      SV  <= SV ? ~bc : catch_;
      SRF <= sready;
      RD  <= sready;
      PV  <= bc ? spv : 1'b1;
    end
  end
  always @(posedge nvdla_core_clk) begin
    if (catch_) SD <= mc_int_wr_req_pd_d0;
    if (bc & spv) PD <= spd;
  end
endmodule
