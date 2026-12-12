module HLS_fp17_mul_core_chn_b_rsci_chn_b_wait_dp (
  input nvdla_core_clk,
  input nvdla_core_rstn,
  input chn_b_rsci_oswt,
  input chn_b_rsci_biwt,
  input chn_b_rsci_bdwt,
  input [16:0] chn_b_rsci_d,
  output chn_b_rsci_bawt,
  output chn_b_rsci_wen_comp,
  output [16:0] chn_b_rsci_d_mxwt
);
  reg chn_b_rsci_bcwt;
  reg [16:0] chn_b_rsci_d_bfwt;
  assign chn_b_rsci_bawt = chn_b_rsci_biwt | chn_b_rsci_bcwt;
  assign chn_b_rsci_wen_comp = (~chn_b_rsci_oswt) | chn_b_rsci_bawt;
  assign chn_b_rsci_d_mxwt = chn_b_rsci_bcwt ? chn_b_rsci_d_bfwt : chn_b_rsci_d;
  always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
      chn_b_rsci_bcwt <= 1'b0;
      chn_b_rsci_d_bfwt <= 17'd0;
    end else begin
      chn_b_rsci_bcwt <= (chn_b_rsci_bcwt | chn_b_rsci_biwt) & ~chn_b_rsci_bdwt;
      chn_b_rsci_d_bfwt <= chn_b_rsci_d_mxwt;
    end
  end
endmodule
