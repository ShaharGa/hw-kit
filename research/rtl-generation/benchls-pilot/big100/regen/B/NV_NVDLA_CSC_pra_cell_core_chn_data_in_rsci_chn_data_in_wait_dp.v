module NV_NVDLA_CSC_pra_cell_core_chn_data_in_rsci_chn_data_in_wait_dp (
    input  wire         nvdla_core_clk,
    input  wire         nvdla_core_rstn,
    input  wire         chn_data_in_rsci_oswt,
    input  wire         chn_data_in_rsci_biwt,
    input  wire         chn_data_in_rsci_bdwt,
    input  wire [255:0] chn_data_in_rsci_d,
    output wire         chn_data_in_rsci_bawt,
    output wire         chn_data_in_rsci_wen_comp,
    output wire [255:0] chn_data_in_rsci_d_mxwt
);

reg bcwt;
reg [255:0] bfwt;

assign chn_data_in_rsci_bawt = chn_data_in_rsci_biwt | bcwt;
assign chn_data_in_rsci_wen_comp = ~chn_data_in_rsci_oswt | chn_data_in_rsci_bawt;
assign chn_data_in_rsci_d_mxwt = bcwt ? bfwt : chn_data_in_rsci_d;

always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
        bcwt <= 1'b0;
        bfwt <= 256'd0;
    end else begin
        bcwt <= (bcwt | chn_data_in_rsci_biwt) & ~chn_data_in_rsci_bdwt;
        bfwt <= chn_data_in_rsci_d_mxwt;
    end
end

endmodule
