module NV_NVDLA_SDP_MRDMA_IG_pipe_p4 (
    input  wire          nvdla_core_clk,
    input  wire          nvdla_core_rstn,
    input  wire [79-1:0] cv_int_rd_req_pd_d0,
    input  wire          cv_int_rd_req_valid_d0,
    output wire          cv_int_rd_req_ready_d0,
    output wire [79-1:0] cv_int_rd_req_pd_d1,
    output wire          cv_int_rd_req_valid_d1,
    input  wire          cv_int_rd_req_ready_d1
);
    reg sv, srf, r, pv;
    reg [79-1:0] sd, pd;
    wire bc = cv_int_rd_req_ready_d1 | ~pv;
    wire catch = cv_int_rd_req_valid_d0 & srf & ~bc;
    wire sready = sv ? bc : ~catch;
    wire spv = srf ? cv_int_rd_req_valid_d0 : sv;
    wire [79-1:0] spd = srf ? cv_int_rd_req_pd_d0 : sd;
    assign cv_int_rd_req_ready_d0 = r;
    assign cv_int_rd_req_pd_d1 = pd;
    assign cv_int_rd_req_valid_d1 = pv;
    always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
        if (!nvdla_core_rstn) begin
            sv <= 1'b0; srf <= 1'b1; r <= 1'b1; pv <= 1'b0;
        end else begin
            sv <= sv ? ~bc : catch;
            srf <= sready;
            r <= sready;
            pv <= bc ? spv : 1'b1;
        end
    end
    always @(posedge nvdla_core_clk) begin
        if (catch) sd <= cv_int_rd_req_pd_d0;
        if (bc & spv) pd <= spd;
    end
endmodule
