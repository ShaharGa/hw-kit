module NV_NVDLA_CVIF_WRITE_IG_CVT_pipe_p3 (
    nvdla_core_clk,
    nvdla_core_rstn,
    axi_cmd_pd,
    axi_cmd_vld,
    cvif2noc_axi_aw_awready,
    axi_aw_pd,
    axi_cmd_rdy,
    cvif2noc_axi_aw_awvalid
);
input         nvdla_core_clk;
input         nvdla_core_rstn;
input  [69:0] axi_cmd_pd;
input         axi_cmd_vld;
input         cvif2noc_axi_aw_awready;
output [69:0] axi_aw_pd;
output        axi_cmd_rdy;
output        cvif2noc_axi_aw_awvalid;

reg        sv;
reg        rf;
reg        axi_cmd_rdy;
reg        pv;
reg [69:0] sd;
reg [69:0] pd;

wire pr = cvif2noc_axi_aw_awready | ~pv;
wire catch = axi_cmd_vld & rf & ~pr;
wire sr = sv ? pr : ~catch;
wire spv = rf ? axi_cmd_vld : sv;
wire [69:0] spd = rf ? axi_cmd_pd : sd;

always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
        sv <= 1'b0;
        rf <= 1'b1;
        axi_cmd_rdy <= 1'b1;
        pv <= 1'b0;
    end else begin
        sv <= sv ? ~pr : catch;
        rf <= sr;
        axi_cmd_rdy <= sr;
        pv <= pr ? spv : 1'b1;
    end
end

always @(posedge nvdla_core_clk) begin
    if (catch) sd <= axi_cmd_pd;
    if (pr & spv) pd <= spd;
end

assign cvif2noc_axi_aw_awvalid = pv;
assign axi_aw_pd = pd;

endmodule
