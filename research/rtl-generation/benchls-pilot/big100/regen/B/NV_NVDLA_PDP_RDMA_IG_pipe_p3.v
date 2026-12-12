module NV_NVDLA_PDP_RDMA_IG_pipe_p3 (
    input  wire          nvdla_core_clk,
    input  wire          nvdla_core_rstn,
    input  wire [78:0]  mc_int_rd_req_pd_d0,
    input  wire          mc_int_rd_req_valid_d0,
    output reg           mc_int_rd_req_ready_d0,
    output wire [78:0]  mc_int_rd_req_pd_d1,
    output wire          mc_int_rd_req_valid_d1,
    input  wire          mc_int_rd_req_ready_d1
);

reg skid_valid, rdy_flop, pipe_valid;
reg [78:0] skid_data, pipe_data;

wire bc = mc_int_rd_req_ready_d1 | ~pipe_valid;
wire catch_w = mc_int_rd_req_valid_d0 & rdy_flop & ~bc;
wire skid_ready = skid_valid ? bc : ~catch_w;
wire sp_valid = rdy_flop ? mc_int_rd_req_valid_d0 : skid_valid;
wire [78:0] sp_data = rdy_flop ? mc_int_rd_req_pd_d0 : skid_data;

assign mc_int_rd_req_pd_d1 = pipe_data;
assign mc_int_rd_req_valid_d1 = pipe_valid;

always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
        skid_valid <= 1'b0;
        rdy_flop <= 1'b1;
        mc_int_rd_req_ready_d0 <= 1'b1;
        pipe_valid <= 1'b0;
    end else begin
        skid_valid <= skid_valid ? ~bc : catch_w;
        rdy_flop <= skid_ready;
        mc_int_rd_req_ready_d0 <= skid_ready;
        pipe_valid <= bc ? sp_valid : 1'b1;
    end
end

always @(posedge nvdla_core_clk) begin
    if (catch_w) skid_data <= mc_int_rd_req_pd_d0;
    if (bc & sp_valid) pipe_data <= sp_data;
end

endmodule
