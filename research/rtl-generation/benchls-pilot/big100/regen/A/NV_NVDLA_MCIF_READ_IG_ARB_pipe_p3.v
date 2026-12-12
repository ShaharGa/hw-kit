module NV_NVDLA_MCIF_READ_IG_ARB_pipe_p3(nvdla_core_clk, nvdla_core_rstn, arb_src2_rdy, bpt2arb_req2_pd, bpt2arb_req2_valid, arb_src2_pd, arb_src2_vld, bpt2arb_req2_ready);
input nvdla_core_clk;
input nvdla_core_rstn;
input arb_src2_rdy;
input [74:0] bpt2arb_req2_pd;
input bpt2arb_req2_valid;
output [74:0] arb_src2_pd;
output arb_src2_vld;
output bpt2arb_req2_ready;
reg pipe_valid, pipe_ready, skid_valid, skid_ready_flop;
reg [74:0] pipe_data, skid_data;
wire ready_bc = pipe_ready | ~pipe_valid;
assign bpt2arb_req2_ready = ready_bc;
wire catch = pipe_valid & skid_ready_flop & ~arb_src2_rdy;
wire skid_ready = skid_valid ? arb_src2_rdy : ~catch;
always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
  if (!nvdla_core_rstn) begin
    pipe_valid <= 1'b0;
    skid_valid <= 1'b0;
    pipe_ready <= 1'b1;
    skid_ready_flop <= 1'b1;
  end else begin
    pipe_valid <= ready_bc ? bpt2arb_req2_valid : 1'b1;
    skid_valid <= skid_valid ? ~arb_src2_rdy : catch;
    skid_ready_flop <= skid_ready;
    pipe_ready <= skid_ready;
  end
end
always @(posedge nvdla_core_clk) begin
  if (ready_bc & bpt2arb_req2_valid) pipe_data <= bpt2arb_req2_pd;
  if (catch) skid_data <= pipe_data;
end
assign arb_src2_vld = skid_ready_flop ? pipe_valid : skid_valid;
assign arb_src2_pd = skid_ready_flop ? pipe_data : skid_data;
endmodule
