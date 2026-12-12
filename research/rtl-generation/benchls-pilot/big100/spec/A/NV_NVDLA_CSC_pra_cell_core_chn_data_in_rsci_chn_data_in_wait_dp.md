The module NV_NVDLA_CSC_pra_cell_core_chn_data_in_rsci_chn_data_in_wait_dp has no parameters. Inputs are the clock nvdla_core_clk, the active-low asynchronous reset nvdla_core_rstn, and the 1-bit signals chn_data_in_rsci_oswt, chn_data_in_rsci_biwt and chn_data_in_rsci_bdwt, plus the 256-bit data input chn_data_in_rsci_d. Outputs are the 1-bit chn_data_in_rsci_bawt and chn_data_in_rsci_wen_comp and the 256-bit chn_data_in_rsci_d_mxwt.

Internally there is a 1-bit flag bcwt and a 256-bit buffer bfwt, both cleared to zero while reset is low. On each rising clock edge out of reset, bcwt takes the value (bcwt OR biwt) AND NOT bdwt, and bfwt takes the current value of the output d_mxwt.

The outputs are combinational. bawt is biwt OR bcwt. wen_comp is NOT oswt, OR bawt. d_mxwt equals the buffer bfwt when bcwt is 1 and the live input chn_data_in_rsci_d when bcwt is 0. Here the short names stand for the full port names with the chn_data_in_rsci_ prefix.
