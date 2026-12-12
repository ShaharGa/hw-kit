module NV_NVDLA_CVIF_READ_IG_ARB_pipe_p4 (
  input             nvdla_core_clk,
  input             nvdla_core_rstn,
  input             bpt2arb_req3_valid,
  input      [74:0] bpt2arb_req3_pd,
  output            bpt2arb_req3_ready,
  output            arb_src3_vld,
  output     [74:0] arb_src3_pd,
  input             arb_src3_rdy
);
  reg        PV, PR, SV, SRF;
  reg [74:0] PD, SD;
  wire bc     = PR | ~PV;
  wire catch_ = PV & SRF & ~arb_src3_rdy;
  wire sready = SV ? arb_src3_rdy : ~catch_;
  assign bpt2arb_req3_ready = bc;
  assign arb_src3_vld = SRF ? PV : SV;
  assign arb_src3_pd  = SRF ? PD : SD;
  always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
      PV <= 1'b0; PR <= 1'b1; SV <= 1'b0; SRF <= 1'b1;
    end else begin
      PV  <= bc ? bpt2arb_req3_valid : 1'b1;
      PR  <= sready;
      SV  <= SV ? ~arb_src3_rdy : catch_;
      SRF <= sready;
    end
  end
  always @(posedge nvdla_core_clk) begin
    if (bc & bpt2arb_req3_valid) PD <= bpt2arb_req3_pd;
    if (catch_) SD <= PD;
  end
endmodule
