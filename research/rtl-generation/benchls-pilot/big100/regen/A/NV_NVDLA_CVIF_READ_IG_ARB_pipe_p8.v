module NV_NVDLA_CVIF_READ_IG_ARB_pipe_p8 (
    input  wire        nvdla_core_clk,
    input  wire        nvdla_core_rstn,
    input  wire [74:0] bpt2arb_req7_pd,
    input  wire        bpt2arb_req7_valid,
    output wire        bpt2arb_req7_ready,
    output wire [74:0] arb_src7_pd,
    output wire        arb_src7_vld,
    input  wire        arb_src7_rdy
);
    reg pipe_valid, pipe_ready, skid_valid, skid_ready;
    reg [74:0] pipe_data, skid_data;
    wire pipe_accept = pipe_ready | ~pipe_valid;
    assign bpt2arb_req7_ready = pipe_accept;
    wire skid_catch = pipe_valid & skid_ready & ~arb_src7_rdy;
    wire next_ready = skid_valid ? arb_src7_rdy : ~skid_catch;

    always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
        if (!nvdla_core_rstn) begin
            pipe_valid <= 1'b0; pipe_ready <= 1'b1; skid_valid <= 1'b0; skid_ready <= 1'b1;
        end else begin
            pipe_valid <= pipe_accept ? bpt2arb_req7_valid : 1'b1;
            skid_valid <= skid_valid ? ~arb_src7_rdy : skid_catch;
            skid_ready <= next_ready;
            pipe_ready <= next_ready;
        end
    end
    always @(posedge nvdla_core_clk) begin
        if (pipe_accept & bpt2arb_req7_valid) pipe_data <= bpt2arb_req7_pd;
        if (skid_catch) skid_data <= pipe_data;
    end
    assign arb_src7_vld = skid_ready ? pipe_valid : skid_valid;
    assign arb_src7_pd = skid_ready ? pipe_data : skid_data;
endmodule
