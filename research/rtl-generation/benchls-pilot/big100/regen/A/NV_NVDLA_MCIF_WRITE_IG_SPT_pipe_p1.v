module NV_NVDLA_MCIF_WRITE_IG_SPT_pipe_p1 (
    input  wire        nvdla_core_clk,
    input  wire        nvdla_core_rstn,
    input  wire [76:0] arb2spt_cmd_pd,
    input  wire        arb2spt_cmd_valid,
    output wire        arb2spt_cmd_ready,
    output wire [76:0] spt_cmd_pd,
    output wire        spt_cmd_vld,
    input  wire        spt_cmd_rdy
);
    reg vld;
    reg [76:0] data;
    wire accept = spt_cmd_rdy | ~vld;
    assign arb2spt_cmd_ready = accept;
    always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
        if (!nvdla_core_rstn) vld <= 1'b0;
        else vld <= accept ? arb2spt_cmd_valid : 1'b1;
    end
    always @(posedge nvdla_core_clk) begin
        if (accept & arb2spt_cmd_valid) data <= arb2spt_cmd_pd;
    end
    assign spt_cmd_vld = vld;
    assign spt_cmd_pd = data;
endmodule
