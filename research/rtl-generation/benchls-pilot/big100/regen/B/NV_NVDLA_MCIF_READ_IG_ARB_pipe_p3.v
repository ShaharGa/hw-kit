module NV_NVDLA_MCIF_READ_IG_ARB_pipe_p3 (
  input nvdla_core_clk,
  input nvdla_core_rstn,
  input bpt2arb_req2_valid,
  input [74:0] bpt2arb_req2_pd,
  output bpt2arb_req2_ready,
  output arb_src2_vld,
  output [74:0] arb_src2_pd,
  input arb_src2_rdy
);
  reg pv, sv, srf, pr;
  reg [74:0] pd, sd;
  wire R = arb_src2_rdy;
  wire rbc = pr | ~pv;
  wire catch = pv & srf & ~R;
  wire sr = sv ? R : ~catch;
  assign bpt2arb_req2_ready = rbc;
  assign arb_src2_vld = srf ? pv : sv;
  assign arb_src2_pd = srf ? pd : sd;

  always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
      pv <= 1'b0; sv <= 1'b0; srf <= 1'b1; pr <= 1'b1;
    end else begin
      pv <= rbc ? bpt2arb_req2_valid : 1'b1;
      sv <= sv ? ~R : catch;
      srf <= sr;
      pr <= sr;
    end
  end
  always @(posedge nvdla_core_clk) begin
    if (rbc & bpt2arb_req2_valid) pd <= bpt2arb_req2_pd;
    if (catch) sd <= pd;
  end
endmodule
