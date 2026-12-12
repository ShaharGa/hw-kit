module NV_NVDLA_MCIF_WRITE_IG_SPT_pipe_p1 (
    input  wire          nvdla_core_clk,
    input  wire          nvdla_core_rstn,
    input  wire [77-1:0] arb2spt_cmd_pd,
    input  wire          arb2spt_cmd_valid,
    output wire          arb2spt_cmd_ready,
    output wire [77-1:0] spt_cmd_pd,
    output wire          spt_cmd_vld,
    input  wire          spt_cmd_rdy
);
    reg v;
    reg [77-1:0] d;
    wire bc = spt_cmd_rdy | ~v;
    assign arb2spt_cmd_ready = bc;
    assign spt_cmd_pd = d;
    assign spt_cmd_vld = v;
    always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
        if (!nvdla_core_rstn) v <= 1'b0;
        else v <= bc ? arb2spt_cmd_valid : 1'b1;
    end
    always @(posedge nvdla_core_clk) begin
        if (bc & arb2spt_cmd_valid) d <= arb2spt_cmd_pd;
    end
endmodule
