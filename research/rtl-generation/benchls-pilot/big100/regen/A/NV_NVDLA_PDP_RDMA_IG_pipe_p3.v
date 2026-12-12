module NV_NVDLA_PDP_RDMA_IG_pipe_p3 (
    nvdla_core_clk,
    nvdla_core_rstn,
    mc_int_rd_req_pd_d0,
    mc_int_rd_req_ready_d1,
    mc_int_rd_req_valid_d0,
    mc_int_rd_req_pd_d1,
    mc_int_rd_req_ready_d0,
    mc_int_rd_req_valid_d1
);
input         nvdla_core_clk;
input         nvdla_core_rstn;
input  [78:0] mc_int_rd_req_pd_d0;
input         mc_int_rd_req_ready_d1;
input         mc_int_rd_req_valid_d0;
output [78:0] mc_int_rd_req_pd_d1;
output        mc_int_rd_req_ready_d0;
output        mc_int_rd_req_valid_d1;

reg        sv;
reg        rf;
reg        mc_int_rd_req_ready_d0;
reg        pv;
reg [78:0] sd;
reg [78:0] pd;

wire pr = mc_int_rd_req_ready_d1 | ~pv;
wire catch = mc_int_rd_req_valid_d0 & rf & ~pr;
wire sr = sv ? pr : ~catch;
wire spv = rf ? mc_int_rd_req_valid_d0 : sv;
wire [78:0] spd = rf ? mc_int_rd_req_pd_d0 : sd;

always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
        sv <= 1'b0;
        rf <= 1'b1;
        mc_int_rd_req_ready_d0 <= 1'b1;
        pv <= 1'b0;
    end else begin
        sv <= sv ? ~pr : catch;
        rf <= sr;
        mc_int_rd_req_ready_d0 <= sr;
        pv <= pr ? spv : 1'b1;
    end
end

always @(posedge nvdla_core_clk) begin
    if (catch) sd <= mc_int_rd_req_pd_d0;
    if (pr & spv) pd <= spd;
end

assign mc_int_rd_req_valid_d1 = pv;
assign mc_int_rd_req_pd_d1 = pd;

endmodule
