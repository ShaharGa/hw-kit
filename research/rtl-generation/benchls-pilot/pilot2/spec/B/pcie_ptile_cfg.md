# pcie_ptile_cfg

Parameter: PF_COUNT = 1 (only function 0 exists).

## Ports
| name | dir | width | meaning |
|---|---|---|---|
| clk | in | 1 | clock, rising edge |
| rst | in | 1 | synchronous reset, active high |
| tl_cfg_ctl | in | 16 | config data word (ctl) |
| tl_cfg_add | in | 5 | config address (hex below) |
| tl_cfg_func | in | 3 | function number |
| cfg_memory_space_en | out | 1 | 00:ctl[15] |
| cfg_ido_cpl_en | out | 1 | 00:ctl[14] |
| cfg_perr_en | out | 1 | 00:ctl[13] |
| cfg_serr_en | out | 1 | 00:ctl[12] |
| cfg_fatal_err_rpt_en | out | 1 | 00:ctl[11] |
| cfg_nonfatal_err_rpt_en | out | 1 | 00:ctl[10] |
| cfg_corr_err_rpt_en | out | 1 | 00:ctl[9] |
| cfg_unsupported_req_rpt_en | out | 1 | 00:ctl[8] |
| cfg_bus_master_en | out | 1 | 00:ctl[7] |
| cfg_ext_tag_en | out | 1 | 00:ctl[6] |
| cfg_max_read_request_size | out | 3 | 00:ctl[5:3] |
| cfg_max_payload_size | out | 3 | 00:ctl[2:0] |
| cfg_ido_request_en | out | 1 | 01:ctl[15] |
| cfg_no_snoop_en | out | 1 | 01:ctl[14] |
| cfg_relaxed_ordering_en | out | 1 | 01:ctl[13] |
| cfg_device_num | out | 5 | 01:ctl[12:8] |
| cfg_bus_num | out | 8 | 01:ctl[7:0] |
| cfg_pm_no_soft_rst | out | 1 | 02:ctl[15] |
| cfg_rcb_ctrl | out | 1 | 02:ctl[14] |
| cfg_irq_disable | out | 1 | 02:ctl[13] |
| cfg_pcie_cap_irq_msg_num | out | 5 | 02:ctl[12:8] |
| cfg_sys_pwr_ctrl | out | 1 | 02:ctl[4] |
| cfg_sys_atten_ind_ctrl | out | 2 | 02:ctl[3:2] |
| cfg_sys_pwr_ind_ctrl | out | 2 | 02:ctl[1:0] |
| cfg_num_vf | out | 16 | 03:ctl |
| cfg_atomic_egress_block | out | 1 | 04:ctl[14] |
| cfg_ats_stu | out | 5 | 04:ctl[13:9] |
| cfg_ats_cache_en | out | 1 | 04:ctl[8] |
| cfg_ari_forward_en | out | 1 | 04:ctl[7] |
| cfg_atomic_request_en | out | 1 | 04:ctl[6] |
| cfg_tph_st_mode | out | 3 | 04:ctl[5:3] |
| cfg_tph_en | out | 2 | 04:ctl[2:1] |
| cfg_vf_en | out | 1 | 04:ctl[0] |
| cfg_an_link_speed | out | 4 | 05:ctl[15:12] |
| cfg_start_vf_index | out | 11 | 05:ctl[11:1] |
| cfg_msi_address | out | 64 | 06:ctl→[15:0], 07:ctl→[31:16], 08:ctl→[47:32], 09:ctl→[63:48] |
| cfg_msi_mask | out | 32 | 0A:ctl→[15:0], 0B:ctl→[31:16] |
| cfg_send_f_err | out | 1 | 0C:ctl[15] |
| cfg_send_nf_err | out | 1 | 0C:ctl[14] |
| cfg_send_cor_err | out | 1 | 0C:ctl[13] |
| cfg_aer_irq_msg_num | out | 5 | 0C:ctl[12:8] |
| cfg_msi_ext_data_en | out | 1 | 0C:ctl[7] |
| cfg_msix_func_mask | out | 1 | 0C:ctl[6] |
| cfg_msix_enable | out | 1 | 0C:ctl[5] |
| cfg_multiple_msi_enable | out | 3 | 0C:ctl[4:2] |
| cfg_64bit_msi | out | 1 | 0C:ctl[1] |
| cfg_msi_enable | out | 1 | 0C:ctl[0] |
| cfg_msi_data | out | 32 | 0D:ctl→[15:0], 1D:ctl→[31:16] |
| cfg_aer_uncor_err_mask | out | 32 | 0E:ctl→[15:0]; [31:16] reset-only (0F writes nothing) |
| cfg_aer_corr_err_mask | out | 32 | 10:ctl→[15:0]; [31:16] reset-only (11 writes nothing) |
| cfg_aer_uncor_err_severity | out | 32 | 12:ctl→[15:0]; [31:16] reset-only (13 writes nothing) |
| cfg_acs_egress_ctrl_vec | out | 8 | 14:ctl[15:8] |
| cfg_acs_func_grp_en | out | 1 | 14:ctl[7] |
| cfg_acs_p2p_direct_tranl_en | out | 1 | 14:ctl[6] |
| cfg_acs_egress_ctrl_en | out | 1 | 14:ctl[5] |
| cfg_acs_up_forward_en | out | 1 | 14:ctl[4] |
| cfg_acs_p2p_compl_redirect_en | out | 1 | 14:ctl[3] |
| cfg_acs_p2p_req_redirect_en | out | 1 | 14:ctl[2] |
| cfg_acs_at_blocking_en | out | 1 | 14:ctl[1] |
| cfg_acs_validation_en | out | 1 | 14:ctl[0] |
| cfg_10b_tag_req_en | out | 1 | 15:ctl[14] |
| cfg_vf_10b_tag_req_en | out | 1 | 15:ctl[13] |
| cfg_prs_response_failure | out | 1 | 15:ctl[12] |
| cfg_prs_uprgi | out | 1 | 15:ctl[11] |
| cfg_prs_stopped | out | 1 | 15:ctl[10] |
| cfg_prs_reset | out | 1 | 15:ctl[9] |
| cfg_prs_enable | out | 1 | 15:ctl[8] |
| cfg_ari_func_grp | out | 3 | 15:ctl[2:0] |
| cfg_prs_outstanding_allocation | out | 32 | 16:ctl→[15:0], 17:ctl→[31:16] |
| cfg_disable_ltr_clr_msg | out | 1 | 18:ctl[9] |
| cfg_ltr_m_en | out | 1 | 18:ctl[8] |
| cfg_fc_ph_cdts_inf | out | 1 | 18:ctl[7] |
| cfg_fc_pd_cdts_inf | out | 1 | 18:ctl[6] |
| cfg_fc_ch_cdts_inf | out | 1 | 18:ctl[5] |
| cfg_fc_cd_cdts_inf | out | 1 | 18:ctl[4] |
| cfg_end2end_tlp_pfx_blck | out | 1 | 18:ctl[3] |
| cfg_pf_pasid_en | out | 1 | 18:ctl[2] |
| cfg_pf_pasid_execute_perm_en | out | 1 | 18:ctl[1] |
| cfg_pf_pasid_priv_mode_en | out | 1 | 18:ctl[0] |
| cfg_atten_button_pressed_en | out | 1 | 19:ctl[8] |
| cfg_cfg_pwr_fault_det_en | out | 1 | 19:ctl[7] |
| cfg_mrl_sensor_chged_en | out | 1 | 19:ctl[6] |
| cfg_pre_det_chged_en | out | 1 | 19:ctl[5] |
| cfg_hp_int_en | out | 1 | 19:ctl[4] |
| cfg_cmd_cpled_int_en | out | 1 | 19:ctl[3] |
| cfg_dll_state_change_en | out | 1 | 19:ctl[2] |
| cfg_hp_slot_ctrl_access | out | 1 | 19:ctl[1] |
| cfg_br_ctrl_serren | out | 1 | 19:ctl[0] |
| cfg_ltr_max_latency | out | 32 | 1A:ctl→[15:0], 1B:ctl→[31:16] |
| cfg_tc_enable | out | 8 | 1C:ctl[15:8] |
| cfg_an_link_width | out | 6 | 1C:ctl[5:0] |

Every output is a register driven directly to the port. Meaning column = write source "AA:ctl[h:l]" = on address AA (hex) the field takes tl_cfg_ctl[h:l]; "→[h:l]" = only that slice of the output is written, other bits hold.

## Register update (each rising clk edge)
| priority | condition | action |
|---|---|---|
| 1 | rst=1 | every output register := 0 (all bits) |
| 2 | rst=0, tl_cfg_func=0 | for tl_cfg_add, write the fields listed for that address; all other registers/bits hold |
| 3 | rst=0, tl_cfg_func!=0 (1..7) | all hold |

Addresses 0x0F, 0x11, 0x13, 0x1E, 0x1F write nothing. Bits of tl_cfg_ctl not listed for an address are ignored. No reset value before first rst (uninitialised).

## Python reference model
```python
W={'cfg_memory_space_en':1,'cfg_ido_cpl_en':1,'cfg_perr_en':1,'cfg_serr_en':1,'cfg_fatal_err_rpt_en':1,'cfg_nonfatal_err_rpt_en':1,'cfg_corr_err_rpt_en':1,'cfg_unsupported_req_rpt_en':1,'cfg_bus_master_en':1,'cfg_ext_tag_en':1,'cfg_max_read_request_size':3,'cfg_max_payload_size':3,'cfg_ido_request_en':1,'cfg_no_snoop_en':1,'cfg_relaxed_ordering_en':1,'cfg_device_num':5,'cfg_bus_num':8,'cfg_pm_no_soft_rst':1,'cfg_rcb_ctrl':1,'cfg_irq_disable':1,'cfg_pcie_cap_irq_msg_num':5,'cfg_sys_pwr_ctrl':1,'cfg_sys_atten_ind_ctrl':2,'cfg_sys_pwr_ind_ctrl':2,'cfg_num_vf':16,'cfg_atomic_egress_block':1,'cfg_ats_stu':5,'cfg_ats_cache_en':1,'cfg_ari_forward_en':1,'cfg_atomic_request_en':1,'cfg_tph_st_mode':3,'cfg_tph_en':2,'cfg_vf_en':1,'cfg_an_link_speed':4,'cfg_start_vf_index':11,'cfg_msi_address':64,'cfg_msi_mask':32,'cfg_send_f_err':1,'cfg_send_nf_err':1,'cfg_send_cor_err':1,'cfg_aer_irq_msg_num':5,'cfg_msi_ext_data_en':1,'cfg_msix_func_mask':1,'cfg_msix_enable':1,'cfg_multiple_msi_enable':3,'cfg_64bit_msi':1,'cfg_msi_enable':1,'cfg_msi_data':32,'cfg_aer_uncor_err_mask':32,'cfg_aer_corr_err_mask':32,'cfg_aer_uncor_err_severity':32,'cfg_acs_egress_ctrl_vec':8,'cfg_acs_func_grp_en':1,'cfg_acs_p2p_direct_tranl_en':1,'cfg_acs_egress_ctrl_en':1,'cfg_acs_up_forward_en':1,'cfg_acs_p2p_compl_redirect_en':1,'cfg_acs_p2p_req_redirect_en':1,'cfg_acs_at_blocking_en':1,'cfg_acs_validation_en':1,'cfg_10b_tag_req_en':1,'cfg_vf_10b_tag_req_en':1,'cfg_prs_response_failure':1,'cfg_prs_uprgi':1,'cfg_prs_stopped':1,'cfg_prs_reset':1,'cfg_prs_enable':1,'cfg_ari_func_grp':3,'cfg_prs_outstanding_allocation':32,'cfg_disable_ltr_clr_msg':1,'cfg_ltr_m_en':1,'cfg_fc_ph_cdts_inf':1,'cfg_fc_pd_cdts_inf':1,'cfg_fc_ch_cdts_inf':1,'cfg_fc_cd_cdts_inf':1,'cfg_end2end_tlp_pfx_blck':1,'cfg_pf_pasid_en':1,'cfg_pf_pasid_execute_perm_en':1,'cfg_pf_pasid_priv_mode_en':1,'cfg_atten_button_pressed_en':1,'cfg_cfg_pwr_fault_det_en':1,'cfg_mrl_sensor_chged_en':1,'cfg_pre_det_chged_en':1,'cfg_hp_int_en':1,'cfg_cmd_cpled_int_en':1,'cfg_dll_state_change_en':1,'cfg_hp_slot_ctrl_access':1,'cfg_br_ctrl_serren':1,'cfg_ltr_max_latency':32,'cfg_tc_enable':8,'cfg_an_link_width':6}
MAP={0:[('cfg_memory_space_en',0,15,1),('cfg_ido_cpl_en',0,14,1),('cfg_perr_en',0,13,1),('cfg_serr_en',0,12,1),('cfg_fatal_err_rpt_en',0,11,1),('cfg_nonfatal_err_rpt_en',0,10,1),('cfg_corr_err_rpt_en',0,9,1),('cfg_unsupported_req_rpt_en',0,8,1),('cfg_bus_master_en',0,7,1),('cfg_ext_tag_en',0,6,1),('cfg_max_read_request_size',0,3,3),('cfg_max_payload_size',0,0,3)],1:[('cfg_ido_request_en',0,15,1),('cfg_no_snoop_en',0,14,1),('cfg_relaxed_ordering_en',0,13,1),('cfg_device_num',0,8,5),('cfg_bus_num',0,0,8)],2:[('cfg_pm_no_soft_rst',0,15,1),('cfg_rcb_ctrl',0,14,1),('cfg_irq_disable',0,13,1),('cfg_pcie_cap_irq_msg_num',0,8,5),('cfg_sys_pwr_ctrl',0,4,1),('cfg_sys_atten_ind_ctrl',0,2,2),('cfg_sys_pwr_ind_ctrl',0,0,2)],3:[('cfg_num_vf',0,0,16)],4:[('cfg_atomic_egress_block',0,14,1),('cfg_ats_stu',0,9,5),('cfg_ats_cache_en',0,8,1),('cfg_ari_forward_en',0,7,1),('cfg_atomic_request_en',0,6,1),('cfg_tph_st_mode',0,3,3),('cfg_tph_en',0,1,2),('cfg_vf_en',0,0,1)],5:[('cfg_an_link_speed',0,12,4),('cfg_start_vf_index',0,1,11)],6:[('cfg_msi_address',0,0,16)],7:[('cfg_msi_address',16,0,16)],8:[('cfg_msi_address',32,0,16)],9:[('cfg_msi_address',48,0,16)],10:[('cfg_msi_mask',0,0,16)],11:[('cfg_msi_mask',16,0,16)],12:[('cfg_send_f_err',0,15,1),('cfg_send_nf_err',0,14,1),('cfg_send_cor_err',0,13,1),('cfg_aer_irq_msg_num',0,8,5),('cfg_msi_ext_data_en',0,7,1),('cfg_msix_func_mask',0,6,1),('cfg_msix_enable',0,5,1),('cfg_multiple_msi_enable',0,2,3),('cfg_64bit_msi',0,1,1),('cfg_msi_enable',0,0,1)],13:[('cfg_msi_data',0,0,16)],14:[('cfg_aer_uncor_err_mask',0,0,16)],16:[('cfg_aer_corr_err_mask',0,0,16)],18:[('cfg_aer_uncor_err_severity',0,0,16)],20:[('cfg_acs_egress_ctrl_vec',0,8,8),('cfg_acs_func_grp_en',0,7,1),('cfg_acs_p2p_direct_tranl_en',0,6,1),('cfg_acs_egress_ctrl_en',0,5,1),('cfg_acs_up_forward_en',0,4,1),('cfg_acs_p2p_compl_redirect_en',0,3,1),('cfg_acs_p2p_req_redirect_en',0,2,1),('cfg_acs_at_blocking_en',0,1,1),('cfg_acs_validation_en',0,0,1)],21:[('cfg_10b_tag_req_en',0,14,1),('cfg_vf_10b_tag_req_en',0,13,1),('cfg_prs_response_failure',0,12,1),('cfg_prs_uprgi',0,11,1),('cfg_prs_stopped',0,10,1),('cfg_prs_reset',0,9,1),('cfg_prs_enable',0,8,1),('cfg_ari_func_grp',0,0,3)],22:[('cfg_prs_outstanding_allocation',0,0,16)],23:[('cfg_prs_outstanding_allocation',16,0,16)],24:[('cfg_disable_ltr_clr_msg',0,9,1),('cfg_ltr_m_en',0,8,1),('cfg_fc_ph_cdts_inf',0,7,1),('cfg_fc_pd_cdts_inf',0,6,1),('cfg_fc_ch_cdts_inf',0,5,1),('cfg_fc_cd_cdts_inf',0,4,1),('cfg_end2end_tlp_pfx_blck',0,3,1),('cfg_pf_pasid_en',0,2,1),('cfg_pf_pasid_execute_perm_en',0,1,1),('cfg_pf_pasid_priv_mode_en',0,0,1)],25:[('cfg_atten_button_pressed_en',0,8,1),('cfg_cfg_pwr_fault_det_en',0,7,1),('cfg_mrl_sensor_chged_en',0,6,1),('cfg_pre_det_chged_en',0,5,1),('cfg_hp_int_en',0,4,1),('cfg_cmd_cpled_int_en',0,3,1),('cfg_dll_state_change_en',0,2,1),('cfg_hp_slot_ctrl_access',0,1,1),('cfg_br_ctrl_serren',0,0,1)],26:[('cfg_ltr_max_latency',0,0,16)],27:[('cfg_ltr_max_latency',16,0,16)],28:[('cfg_tc_enable',0,8,8),('cfg_an_link_width',0,0,6)],29:[('cfg_msi_data',16,0,16)]}
class M:
    def reset(s): s.r={k:0 for k in W}
    def step(s,i):  # i: rst, tl_cfg_ctl, tl_cfg_add, tl_cfg_func; returns registers after edge
        if i['rst']: s.reset()
        elif i['tl_cfg_func']==0:
            c=i['tl_cfg_ctl']
            for n,d,l,w in MAP.get(i['tl_cfg_add'],[]):
                m=(1<<w)-1
                s.r[n]=s.r[n]&~(m<<d)|((c>>l)&m)<<d
        return dict(s.r)
```
MAP entries: (output, dest lsb, ctl lsb, width).
