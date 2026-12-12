The module SDP_X_X_relu_core_chn_relu_in_rsci_chn_relu_in_wait_ctrl is a handshake control block. All ports are one bit wide. Inputs are nvdla_core_clk (clock), nvdla_core_rstn (active-low asynchronous reset), chn_relu_in_rsci_oswt, core_wen, chn_relu_in_rsci_iswt0, chn_relu_in_rsci_ld_core_psct, core_wten and chn_relu_in_rsci_vd. Outputs are chn_relu_in_rsci_biwt, chn_relu_in_rsci_bdwt and chn_relu_in_rsci_ld_core_sct.

There is one internal flag register, cleared to zero asynchronously while nvdla_core_rstn is low and otherwise updated on each rising edge of nvdla_core_clk. Define a pending-start signal as chn_relu_in_rsci_iswt0 high while core_wten is low, and an active signal as the OR of the pending-start signal and the flag.

chn_relu_in_rsci_biwt is the AND of the active signal and chn_relu_in_rsci_vd. chn_relu_in_rsci_bdwt is the AND of chn_relu_in_rsci_oswt and core_wen. chn_relu_in_rsci_ld_core_sct is the AND of chn_relu_in_rsci_ld_core_psct and the active signal.

On each rising clock edge out of reset, the flag becomes one if the active signal is one and chn_relu_in_rsci_biwt is zero; otherwise it becomes zero. In other words, a started request stays pending until it completes when chn_relu_in_rsci_vd is seen.
