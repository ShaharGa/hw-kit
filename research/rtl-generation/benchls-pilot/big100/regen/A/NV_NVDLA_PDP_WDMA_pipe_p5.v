module NV_NVDLA_PDP_WDMA_pipe_p5(nvdla_core_clk_orig, nvdla_core_rstn, cv_int_wr_req_pd_d0, cv_int_wr_req_valid_d0, cv_int_wr_req_ready_d1, cv_int_wr_req_pd_d1, cv_int_wr_req_valid_d1, cv_int_wr_req_ready_d0);
input nvdla_core_clk_orig;
input nvdla_core_rstn;
input [514:0] cv_int_wr_req_pd_d0;
input cv_int_wr_req_valid_d0;
input cv_int_wr_req_ready_d1;
output [514:0] cv_int_wr_req_pd_d1;
output cv_int_wr_req_valid_d1;
output reg cv_int_wr_req_ready_d0;
reg skid_valid, skid_ready_flop, pipe_valid;
reg [514:0] skid_data, pipe_data;
wire ready_bc = cv_int_wr_req_ready_d1 | ~pipe_valid;
wire catch = cv_int_wr_req_valid_d0 & skid_ready_flop & ~ready_bc;
wire skid_ready = skid_valid ? ready_bc : ~catch;
wire sv = skid_ready_flop ? cv_int_wr_req_valid_d0 : skid_valid;
wire [514:0] sd = skid_ready_flop ? cv_int_wr_req_pd_d0 : skid_data;
always @(posedge nvdla_core_clk_orig or negedge nvdla_core_rstn) begin
  if (!nvdla_core_rstn) begin
    skid_valid <= 1'b0;
    pipe_valid <= 1'b0;
    skid_ready_flop <= 1'b1;
    cv_int_wr_req_ready_d0 <= 1'b1;
  end else begin
    skid_valid <= skid_valid ? ~ready_bc : catch;
    skid_ready_flop <= skid_ready;
    cv_int_wr_req_ready_d0 <= skid_ready;
    pipe_valid <= ready_bc ? sv : 1'b1;
  end
end
always @(posedge nvdla_core_clk_orig) begin
  if (catch) skid_data <= cv_int_wr_req_pd_d0;
  if (ready_bc & sv) pipe_data <= sd;
end
assign cv_int_wr_req_valid_d1 = pipe_valid;
assign cv_int_wr_req_pd_d1 = pipe_data;
endmodule
