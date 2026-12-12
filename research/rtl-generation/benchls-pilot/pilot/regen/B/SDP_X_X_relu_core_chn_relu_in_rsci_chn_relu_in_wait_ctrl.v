module SDP_X_X_relu_core_chn_relu_in_rsci_chn_relu_in_wait_ctrl (
  input nvdla_core_clk,
  input nvdla_core_rstn,
  input chn_relu_in_rsci_oswt,
  input core_wen,
  input chn_relu_in_rsci_iswt0,
  input chn_relu_in_rsci_ld_core_psct,
  input core_wten,
  input chn_relu_in_rsci_vd,
  output chn_relu_in_rsci_biwt,
  output chn_relu_in_rsci_bdwt,
  output chn_relu_in_rsci_ld_core_sct
);
  reg chn_relu_in_rsci_icwt;
  wire pdswt0 = (~core_wten) & chn_relu_in_rsci_iswt0;
  wire ogwt = pdswt0 | chn_relu_in_rsci_icwt;
  assign chn_relu_in_rsci_biwt = ogwt & chn_relu_in_rsci_vd;
  assign chn_relu_in_rsci_bdwt = chn_relu_in_rsci_oswt & core_wen;
  assign chn_relu_in_rsci_ld_core_sct = chn_relu_in_rsci_ld_core_psct & ogwt;
  always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) chn_relu_in_rsci_icwt <= 1'b0;
    else chn_relu_in_rsci_icwt <= (chn_relu_in_rsci_icwt | pdswt0) & ~chn_relu_in_rsci_biwt;
  end
endmodule
