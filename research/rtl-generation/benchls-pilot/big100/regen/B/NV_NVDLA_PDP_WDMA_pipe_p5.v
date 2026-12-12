module NV_NVDLA_PDP_WDMA_pipe_p5 (
  input nvdla_core_clk_orig,
  input nvdla_core_rstn,
  input cv_int_wr_req_valid_d0,
  input [514:0] cv_int_wr_req_pd_d0,
  output cv_int_wr_req_ready_d0,
  output cv_int_wr_req_valid_d1,
  output [514:0] cv_int_wr_req_pd_d1,
  input cv_int_wr_req_ready_d1
);
  reg sv, srf, rd0, pv;
  reg [514:0] sd, pd;
  wire V = cv_int_wr_req_valid_d0;
  wire [514:0] D = cv_int_wr_req_pd_d0;
  wire R = cv_int_wr_req_ready_d1;
  wire rbc = R | ~pv;
  wire catch = V & srf & ~rbc;
  wire sr = sv ? rbc : ~catch;
  wire spv = srf ? V : sv;
  wire [514:0] spd = srf ? D : sd;
  always @(posedge nvdla_core_clk_orig or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
      sv <= 1'b0; srf <= 1'b1; rd0 <= 1'b1; pv <= 1'b0;
    end else begin
      sv <= sv ? ~rbc : catch;
      srf <= sr;
      rd0 <= sr;
      pv <= rbc ? spv : 1'b1;
    end
  end
  always @(posedge nvdla_core_clk_orig) begin
    if (catch) sd <= D;
    if (rbc & spv) pd <= spd;
  end
  assign cv_int_wr_req_ready_d0 = rd0;
  assign cv_int_wr_req_valid_d1 = pv;
  assign cv_int_wr_req_pd_d1 = pd;
endmodule
