module NV_NVDLA_CVIF_READ_IG_ARB_pipe_p4 (
  input  wire        nvdla_core_clk,
  input  wire        nvdla_core_rstn,
  input  wire [74:0] bpt2arb_req3_pd,
  input  wire        bpt2arb_req3_valid,
  input  wire        arb_src3_rdy,
  output wire [74:0] arb_src3_pd,
  output wire        arb_src3_vld,
  output wire        bpt2arb_req3_ready
);
  reg        p_valid, p_ready, s_valid, s_ready;
  reg [74:0] p_data, s_data;
  wire bc_ready = p_ready | ~p_valid;
  wire catch    = p_valid & s_ready & ~arb_src3_rdy;
  wire nrdy     = s_valid ? arb_src3_rdy : ~catch;
  assign bpt2arb_req3_ready = bc_ready;
  assign arb_src3_vld = s_ready ? p_valid : s_valid;
  assign arb_src3_pd  = s_ready ? p_data  : s_data;
  always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
      p_valid <= 1'b0; p_ready <= 1'b1; s_valid <= 1'b0; s_ready <= 1'b1;
    end else begin
      p_valid <= bc_ready ? bpt2arb_req3_valid : 1'b1;
      s_valid <= s_valid ? ~arb_src3_rdy : catch;
      s_ready <= nrdy;
      p_ready <= nrdy;
    end
  end
  always @(posedge nvdla_core_clk) begin
    if (bc_ready & bpt2arb_req3_valid) p_data <= bpt2arb_req3_pd;
    if (catch) s_data <= p_data;
  end
endmodule
