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
  reg flag;
  wire pstart = chn_relu_in_rsci_iswt0 & ~core_wten;
  wire active = pstart | flag;
  assign chn_relu_in_rsci_biwt = active & chn_relu_in_rsci_vd;
  assign chn_relu_in_rsci_bdwt = chn_relu_in_rsci_oswt & core_wen;
  assign chn_relu_in_rsci_ld_core_sct = chn_relu_in_rsci_ld_core_psct & active;
  always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) flag <= 1'b0;
    else flag <= active & ~chn_relu_in_rsci_biwt;
  end
endmodule
