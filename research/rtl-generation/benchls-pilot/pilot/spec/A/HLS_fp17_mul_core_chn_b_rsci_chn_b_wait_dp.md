The module HLS_fp17_mul_core_chn_b_rsci_chn_b_wait_dp has the following ports. Inputs are nvdla_core_clk (clock), nvdla_core_rstn (active-low asynchronous reset), chn_b_rsci_oswt, chn_b_rsci_biwt and chn_b_rsci_bdwt, each one bit, and chn_b_rsci_d, 17 bits. Outputs are chn_b_rsci_bawt and chn_b_rsci_wen_comp, each one bit, and chn_b_rsci_d_mxwt, 17 bits.

Internally there is a one-bit flag register and a 17-bit data buffer register, both clocked on the rising edge of nvdla_core_clk and both cleared to zero asynchronously whenever nvdla_core_rstn is low.

The output chn_b_rsci_bawt is the OR of chn_b_rsci_biwt and the flag. The output chn_b_rsci_wen_comp is high when chn_b_rsci_oswt is low or when chn_b_rsci_bawt is high. The output chn_b_rsci_d_mxwt equals the data buffer when the flag is one and equals the input chn_b_rsci_d when the flag is zero.

On each rising clock edge when not in reset, the flag is loaded with one if either the flag or chn_b_rsci_biwt is currently one and chn_b_rsci_bdwt is zero; otherwise it is loaded with zero. In the same edge the data buffer is loaded with the current value of chn_b_rsci_d_mxwt, so it captures the incoming data while the flag is zero and holds its value while the flag is one.
