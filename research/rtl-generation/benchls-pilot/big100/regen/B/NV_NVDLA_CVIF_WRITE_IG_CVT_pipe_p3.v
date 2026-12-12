module NV_NVDLA_CVIF_WRITE_IG_CVT_pipe_p3 (
    input  wire          nvdla_core_clk,
    input  wire          nvdla_core_rstn,
    input  wire [69:0]  axi_cmd_pd,
    input  wire          axi_cmd_vld,
    output reg           axi_cmd_rdy,
    output wire [69:0]  axi_aw_pd,
    output wire          cvif2noc_axi_aw_awvalid,
    input  wire          cvif2noc_axi_aw_awready
);

reg skid_valid, rdy_flop, pipe_valid;
reg [69:0] skid_data, pipe_data;

wire bc = cvif2noc_axi_aw_awready | ~pipe_valid;
wire catch_w = axi_cmd_vld & rdy_flop & ~bc;
wire skid_ready = skid_valid ? bc : ~catch_w;
wire sp_valid = rdy_flop ? axi_cmd_vld : skid_valid;
wire [69:0] sp_data = rdy_flop ? axi_cmd_pd : skid_data;

assign axi_aw_pd = pipe_data;
assign cvif2noc_axi_aw_awvalid = pipe_valid;

always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
        skid_valid <= 1'b0;
        rdy_flop <= 1'b1;
        axi_cmd_rdy <= 1'b1;
        pipe_valid <= 1'b0;
    end else begin
        skid_valid <= skid_valid ? ~bc : catch_w;
        rdy_flop <= skid_ready;
        axi_cmd_rdy <= skid_ready;
        pipe_valid <= bc ? sp_valid : 1'b1;
    end
end

always @(posedge nvdla_core_clk) begin
    if (catch_w) skid_data <= axi_cmd_pd;
    if (bc & sp_valid) pipe_data <= sp_data;
end

endmodule
