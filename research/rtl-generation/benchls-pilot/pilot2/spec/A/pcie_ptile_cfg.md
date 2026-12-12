The module is named pcie_ptile_cfg. It captures the time-multiplexed configuration-space information that an Intel P-Tile PCIe hard IP streams out and holds each field in its own output register. It has one parameter, PF_COUNT (number of physical functions), whose value is 1. With that value every per-function field below is exactly one copy wide, and the widths given are the actual port widths.

Inputs: clk (1 bit), rst (1 bit, active-high synchronous reset), tl_cfg_ctl (16 bits, the data word, bits 15 down to 0), tl_cfg_add (5 bits, the register address) and tl_cfg_func (3 bits, the function number).

Every output is a register clocked on the rising edge of clk. Each output is 1 bit wide unless a width is stated. On a clock edge where rst is 1, every output is cleared to zero, and this overrides any write in the same cycle. On a clock edge where rst is 0, a write happens only if tl_cfg_func equals 0 (any nonzero function number is ignored, because only one function exists); then tl_cfg_add selects which outputs are loaded from tl_cfg_ctl as described below, and every output not named for that address keeps its previous value. Outputs are never changed in any other way.

Address 0x00 loads cfg_memory_space_en from tl_cfg_ctl bit 15, cfg_ido_cpl_en from bit 14, cfg_perr_en from bit 13, cfg_serr_en from bit 12, cfg_fatal_err_rpt_en from bit 11, cfg_nonfatal_err_rpt_en from bit 10, cfg_corr_err_rpt_en from bit 9, cfg_unsupported_req_rpt_en from bit 8, cfg_bus_master_en from bit 7, cfg_ext_tag_en from bit 6, the 3-bit cfg_max_read_request_size from bits 5 to 3, and the 3-bit cfg_max_payload_size from bits 2 to 0.

Address 0x01 loads cfg_ido_request_en from bit 15, cfg_no_snoop_en from bit 14, cfg_relaxed_ordering_en from bit 13, the 5-bit cfg_device_num from bits 12 to 8, and the 8-bit cfg_bus_num from bits 7 to 0.

Address 0x02 loads cfg_pm_no_soft_rst from bit 15, cfg_rcb_ctrl from bit 14, cfg_irq_disable from bit 13, the 5-bit cfg_pcie_cap_irq_msg_num from bits 12 to 8, cfg_sys_pwr_ctrl from bit 4, the 2-bit cfg_sys_atten_ind_ctrl from bits 3 to 2, and the 2-bit cfg_sys_pwr_ind_ctrl from bits 1 to 0. Bits 7 to 5 are unused.

Address 0x03 loads the 16-bit cfg_num_vf from all 16 bits.

Address 0x04 loads cfg_atomic_egress_block from bit 14, the 5-bit cfg_ats_stu from bits 13 to 9, cfg_ats_cache_en from bit 8, cfg_ari_forward_en from bit 7, cfg_atomic_request_en from bit 6, the 3-bit cfg_tph_st_mode from bits 5 to 3, the 2-bit cfg_tph_en from bits 2 to 1, and cfg_vf_en from bit 0. Bit 15 is unused.

Address 0x05 loads the 4-bit cfg_an_link_speed from bits 15 to 12 and the 11-bit cfg_start_vf_index from bits 11 to 1. Bit 0 is unused.

The 64-bit output cfg_msi_address is written 16 bits at a time: address 0x06 loads its bits 15 to 0, address 0x07 its bits 31 to 16, address 0x08 its bits 47 to 32 and address 0x09 its bits 63 to 48, each from the whole of tl_cfg_ctl.

The 32-bit output cfg_msi_mask is written by address 0x0A into its bits 15 to 0 and by address 0x0B into its bits 31 to 16.

Address 0x0C loads cfg_send_f_err from bit 15, cfg_send_nf_err from bit 14, cfg_send_cor_err from bit 13, the 5-bit cfg_aer_irq_msg_num from bits 12 to 8, cfg_msi_ext_data_en from bit 7, cfg_msix_func_mask from bit 6, cfg_msix_enable from bit 5, the 3-bit cfg_multiple_msi_enable from bits 4 to 2, cfg_64bit_msi from bit 1, and cfg_msi_enable from bit 0.

The 32-bit output cfg_msi_data is written by address 0x0D into its bits 15 to 0 and by address 0x1D into its bits 31 to 16.

The 32-bit outputs cfg_aer_uncor_err_mask, cfg_aer_corr_err_mask and cfg_aer_uncor_err_severity are written only in their low halves: address 0x0E loads bits 15 to 0 of cfg_aer_uncor_err_mask, address 0x10 loads bits 15 to 0 of cfg_aer_corr_err_mask, and address 0x12 loads bits 15 to 0 of cfg_aer_uncor_err_severity. Addresses 0x0F, 0x11 and 0x13 are decoded but have no effect at all (the intended upper-half write targets bit positions beyond the 32-bit width and is discarded). Consequently bits 31 to 16 of these three outputs are only ever changed by reset, which clears them, and otherwise hold.

Address 0x14 loads the 8-bit cfg_acs_egress_ctrl_vec from bits 15 to 8, cfg_acs_func_grp_en from bit 7, cfg_acs_p2p_direct_tranl_en from bit 6, cfg_acs_egress_ctrl_en from bit 5, cfg_acs_up_forward_en from bit 4, cfg_acs_p2p_compl_redirect_en from bit 3, cfg_acs_p2p_req_redirect_en from bit 2, cfg_acs_at_blocking_en from bit 1, and cfg_acs_validation_en from bit 0.

Address 0x15 loads cfg_10b_tag_req_en from bit 14, cfg_vf_10b_tag_req_en from bit 13, cfg_prs_response_failure from bit 12, cfg_prs_uprgi from bit 11, cfg_prs_stopped from bit 10, cfg_prs_reset from bit 9, cfg_prs_enable from bit 8, and the 3-bit cfg_ari_func_grp from bits 2 to 0. Bits 15 and 7 to 3 are unused.

The 32-bit output cfg_prs_outstanding_allocation is written by address 0x16 into its bits 15 to 0 and by address 0x17 into its bits 31 to 16.

Address 0x18 loads cfg_disable_ltr_clr_msg from bit 9, cfg_ltr_m_en from bit 8, cfg_fc_ph_cdts_inf from bit 7, cfg_fc_pd_cdts_inf from bit 6, cfg_fc_ch_cdts_inf from bit 5, cfg_fc_cd_cdts_inf from bit 4, cfg_end2end_tlp_pfx_blck from bit 3, cfg_pf_pasid_en from bit 2, cfg_pf_pasid_execute_perm_en from bit 1, and cfg_pf_pasid_priv_mode_en from bit 0.

Address 0x19 loads cfg_atten_button_pressed_en from bit 8, cfg_cfg_pwr_fault_det_en from bit 7, cfg_mrl_sensor_chged_en from bit 6, cfg_pre_det_chged_en from bit 5, cfg_hp_int_en from bit 4, cfg_cmd_cpled_int_en from bit 3, cfg_dll_state_change_en from bit 2, cfg_hp_slot_ctrl_access from bit 1, and cfg_br_ctrl_serren from bit 0.

The 32-bit output cfg_ltr_max_latency is written by address 0x1A into its bits 15 to 0 and by address 0x1B into its bits 31 to 16.

Address 0x1C loads the 8-bit cfg_tc_enable from bits 15 to 8 and the 6-bit cfg_an_link_width from bits 5 to 0.

Addresses 0x1E and 0x1F do nothing.

For completeness, the full output list in declaration order is: cfg_memory_space_en, cfg_ido_cpl_en, cfg_perr_en, cfg_serr_en, cfg_fatal_err_rpt_en, cfg_nonfatal_err_rpt_en, cfg_corr_err_rpt_en, cfg_unsupported_req_rpt_en, cfg_bus_master_en, cfg_ext_tag_en, cfg_max_read_request_size, cfg_max_payload_size, cfg_ido_request_en, cfg_no_snoop_en, cfg_relaxed_ordering_en, cfg_device_num, cfg_bus_num, cfg_pm_no_soft_rst, cfg_rcb_ctrl, cfg_irq_disable, cfg_pcie_cap_irq_msg_num, cfg_sys_pwr_ctrl, cfg_sys_atten_ind_ctrl, cfg_sys_pwr_ind_ctrl, cfg_num_vf, cfg_atomic_egress_block, cfg_ats_stu, cfg_ats_cache_en, cfg_ari_forward_en, cfg_atomic_request_en, cfg_tph_st_mode, cfg_tph_en, cfg_vf_en, cfg_an_link_speed, cfg_start_vf_index, cfg_msi_address, cfg_msi_mask, cfg_send_f_err, cfg_send_nf_err, cfg_send_cor_err, cfg_aer_irq_msg_num, cfg_msi_ext_data_en, cfg_msix_func_mask, cfg_msix_enable, cfg_multiple_msi_enable, cfg_64bit_msi, cfg_msi_enable, cfg_msi_data, cfg_aer_uncor_err_mask, cfg_aer_corr_err_mask, cfg_aer_uncor_err_severity, cfg_acs_egress_ctrl_vec, cfg_acs_func_grp_en, cfg_acs_p2p_direct_tranl_en, cfg_acs_egress_ctrl_en, cfg_acs_up_forward_en, cfg_acs_p2p_compl_redirect_en, cfg_acs_p2p_req_redirect_en, cfg_acs_at_blocking_en, cfg_acs_validation_en, cfg_10b_tag_req_en, cfg_vf_10b_tag_req_en, cfg_prs_response_failure, cfg_prs_uprgi, cfg_prs_stopped, cfg_prs_reset, cfg_prs_enable, cfg_ari_func_grp, cfg_prs_outstanding_allocation, cfg_disable_ltr_clr_msg, cfg_ltr_m_en, cfg_fc_ph_cdts_inf, cfg_fc_pd_cdts_inf, cfg_fc_ch_cdts_inf, cfg_fc_cd_cdts_inf, cfg_end2end_tlp_pfx_blck, cfg_pf_pasid_en, cfg_pf_pasid_execute_perm_en, cfg_pf_pasid_priv_mode_en, cfg_atten_button_pressed_en, cfg_cfg_pwr_fault_det_en, cfg_mrl_sensor_chged_en, cfg_pre_det_chged_en, cfg_hp_int_en, cfg_cmd_cpled_int_en, cfg_dll_state_change_en, cfg_hp_slot_ctrl_access, cfg_br_ctrl_serren, cfg_ltr_max_latency, cfg_tc_enable and cfg_an_link_width.
