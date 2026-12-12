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
    reg pv, pr, sv, srf;
    reg [74:0] pd, sd;
    wire bc = pr | ~pv;
    wire catch = pv & srf & ~arb_src7_rdy;
    wire sready = sv ? arb_src7_rdy : ~catch;
    assign bpt2arb_req7_ready = bc;
    assign arb_src7_pd = srf ? pd : sd;
    assign arb_src7_vld = srf ? pv : sv;
    always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
        if (!nvdla_core_rstn) begin
            pv <= 1'b0; pr <= 1'b1; sv <= 1'b0; srf <= 1'b1;
        end else begin
            pv <= bc ? bpt2arb_req7_valid : 1'b1;
            sv <= sv ? ~arb_src7_rdy : catch;
            srf <= sready;
            pr <= sready;
        end
    end
    always @(posedge nvdla_core_clk) begin
        if (bc & bpt2arb_req7_valid) pd <= bpt2arb_req7_pd;
        if (catch) sd <= pd;
    end
endmodule
