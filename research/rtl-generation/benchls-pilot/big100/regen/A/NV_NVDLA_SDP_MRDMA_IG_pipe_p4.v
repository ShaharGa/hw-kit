module NV_NVDLA_SDP_MRDMA_IG_pipe_p4 (
    input  wire         nvdla_core_clk,
    input  wire         nvdla_core_rstn,
    input  wire [78:0] cv_int_rd_req_pd_d0,
    input  wire         cv_int_rd_req_valid_d0,
    output reg          cv_int_rd_req_ready_d0,
    output wire [78:0] cv_int_rd_req_pd_d1,
    output wire         cv_int_rd_req_valid_d1,
    input  wire         cv_int_rd_req_ready_d1
);
    reg skid_valid, skid_ready, pipe_valid;
    reg [78:0] skid_data, pipe_data;
    wire pipe_accept = cv_int_rd_req_ready_d1 | ~pipe_valid;
    wire skid_catch = cv_int_rd_req_valid_d0 & skid_ready & ~pipe_accept;
    wire next_ready = skid_valid ? pipe_accept : ~skid_catch;
    wire iv = skid_ready ? cv_int_rd_req_valid_d0 : skid_valid;
    wire [78:0] id = skid_ready ? cv_int_rd_req_pd_d0 : skid_data;

    always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
        if (!nvdla_core_rstn) begin
            skid_valid <= 1'b0; skid_ready <= 1'b1; cv_int_rd_req_ready_d0 <= 1'b1; pipe_valid <= 1'b0;
        end else begin
            skid_valid <= skid_valid ? ~pipe_accept : skid_catch;
            skid_ready <= next_ready;
            cv_int_rd_req_ready_d0 <= next_ready;
            pipe_valid <= pipe_accept ? iv : 1'b1;
        end
    end
    always @(posedge nvdla_core_clk) begin
        if (skid_catch) skid_data <= cv_int_rd_req_pd_d0;
        if (pipe_accept & iv) pipe_data <= id;
    end
    assign cv_int_rd_req_valid_d1 = pipe_valid;
    assign cv_int_rd_req_pd_d1 = pipe_data;
endmodule
