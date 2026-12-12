module pcie_ptile_cfg #(
  parameter PF_COUNT = 1
) (
  input  wire        clk,
  input  wire        rst,
  input  wire [15:0] tl_cfg_ctl,
  input  wire [4:0]  tl_cfg_add,
  input  wire [2:0]  tl_cfg_func,
  output reg  cfg_memory_space_en,
  output reg  cfg_ido_cpl_en,
  output reg  cfg_perr_en,
  output reg  cfg_serr_en,
  output reg  cfg_fatal_err_rpt_en,
  output reg  cfg_nonfatal_err_rpt_en,
  output reg  cfg_corr_err_rpt_en,
  output reg  cfg_unsupported_req_rpt_en,
  output reg  cfg_bus_master_en,
  output reg  cfg_ext_tag_en,
  output reg  [2:0] cfg_max_read_request_size,
  output reg  [2:0] cfg_max_payload_size,
  output reg  cfg_ido_request_en,
  output reg  cfg_no_snoop_en,
  output reg  cfg_relaxed_ordering_en,
  output reg  [4:0] cfg_device_num,
  output reg  [7:0] cfg_bus_num,
  output reg  cfg_pm_no_soft_rst,
  output reg  cfg_rcb_ctrl,
  output reg  cfg_irq_disable,
  output reg  [4:0] cfg_pcie_cap_irq_msg_num,
  output reg  cfg_sys_pwr_ctrl,
  output reg  [1:0] cfg_sys_atten_ind_ctrl,
  output reg  [1:0] cfg_sys_pwr_ind_ctrl,
  output reg  [15:0] cfg_num_vf,
  output reg  cfg_atomic_egress_block,
  output reg  [4:0] cfg_ats_stu,
  output reg  cfg_ats_cache_en,
  output reg  cfg_ari_forward_en,
  output reg  cfg_atomic_request_en,
  output reg  [2:0] cfg_tph_st_mode,
  output reg  [1:0] cfg_tph_en,
  output reg  cfg_vf_en,
  output reg  [3:0] cfg_an_link_speed,
  output reg  [10:0] cfg_start_vf_index,
  output reg  [63:0] cfg_msi_address,
  output reg  [31:0] cfg_msi_mask,
  output reg  cfg_send_f_err,
  output reg  cfg_send_nf_err,
  output reg  cfg_send_cor_err,
  output reg  [4:0] cfg_aer_irq_msg_num,
  output reg  cfg_msi_ext_data_en,
  output reg  cfg_msix_func_mask,
  output reg  cfg_msix_enable,
  output reg  [2:0] cfg_multiple_msi_enable,
  output reg  cfg_64bit_msi,
  output reg  cfg_msi_enable,
  output reg  [31:0] cfg_msi_data,
  output reg  [31:0] cfg_aer_uncor_err_mask,
  output reg  [31:0] cfg_aer_corr_err_mask,
  output reg  [31:0] cfg_aer_uncor_err_severity,
  output reg  [7:0] cfg_acs_egress_ctrl_vec,
  output reg  cfg_acs_func_grp_en,
  output reg  cfg_acs_p2p_direct_tranl_en,
  output reg  cfg_acs_egress_ctrl_en,
  output reg  cfg_acs_up_forward_en,
  output reg  cfg_acs_p2p_compl_redirect_en,
  output reg  cfg_acs_p2p_req_redirect_en,
  output reg  cfg_acs_at_blocking_en,
  output reg  cfg_acs_validation_en,
  output reg  cfg_10b_tag_req_en,
  output reg  cfg_vf_10b_tag_req_en,
  output reg  cfg_prs_response_failure,
  output reg  cfg_prs_uprgi,
  output reg  cfg_prs_stopped,
  output reg  cfg_prs_reset,
  output reg  cfg_prs_enable,
  output reg  [2:0] cfg_ari_func_grp,
  output reg  [31:0] cfg_prs_outstanding_allocation,
  output reg  cfg_disable_ltr_clr_msg,
  output reg  cfg_ltr_m_en,
  output reg  cfg_fc_ph_cdts_inf,
  output reg  cfg_fc_pd_cdts_inf,
  output reg  cfg_fc_ch_cdts_inf,
  output reg  cfg_fc_cd_cdts_inf,
  output reg  cfg_end2end_tlp_pfx_blck,
  output reg  cfg_pf_pasid_en,
  output reg  cfg_pf_pasid_execute_perm_en,
  output reg  cfg_pf_pasid_priv_mode_en,
  output reg  cfg_atten_button_pressed_en,
  output reg  cfg_cfg_pwr_fault_det_en,
  output reg  cfg_mrl_sensor_chged_en,
  output reg  cfg_pre_det_chged_en,
  output reg  cfg_hp_int_en,
  output reg  cfg_cmd_cpled_int_en,
  output reg  cfg_dll_state_change_en,
  output reg  cfg_hp_slot_ctrl_access,
  output reg  cfg_br_ctrl_serren,
  output reg  [31:0] cfg_ltr_max_latency,
  output reg  [7:0] cfg_tc_enable,
  output reg  [5:0] cfg_an_link_width
);
  always @(posedge clk) begin
    if (rst) begin
      cfg_memory_space_en <= 1'd0;
      cfg_ido_cpl_en <= 1'd0;
      cfg_perr_en <= 1'd0;
      cfg_serr_en <= 1'd0;
      cfg_fatal_err_rpt_en <= 1'd0;
      cfg_nonfatal_err_rpt_en <= 1'd0;
      cfg_corr_err_rpt_en <= 1'd0;
      cfg_unsupported_req_rpt_en <= 1'd0;
      cfg_bus_master_en <= 1'd0;
      cfg_ext_tag_en <= 1'd0;
      cfg_max_read_request_size <= 3'd0;
      cfg_max_payload_size <= 3'd0;
      cfg_ido_request_en <= 1'd0;
      cfg_no_snoop_en <= 1'd0;
      cfg_relaxed_ordering_en <= 1'd0;
      cfg_device_num <= 5'd0;
      cfg_bus_num <= 8'd0;
      cfg_pm_no_soft_rst <= 1'd0;
      cfg_rcb_ctrl <= 1'd0;
      cfg_irq_disable <= 1'd0;
      cfg_pcie_cap_irq_msg_num <= 5'd0;
      cfg_sys_pwr_ctrl <= 1'd0;
      cfg_sys_atten_ind_ctrl <= 2'd0;
      cfg_sys_pwr_ind_ctrl <= 2'd0;
      cfg_num_vf <= 16'd0;
      cfg_atomic_egress_block <= 1'd0;
      cfg_ats_stu <= 5'd0;
      cfg_ats_cache_en <= 1'd0;
      cfg_ari_forward_en <= 1'd0;
      cfg_atomic_request_en <= 1'd0;
      cfg_tph_st_mode <= 3'd0;
      cfg_tph_en <= 2'd0;
      cfg_vf_en <= 1'd0;
      cfg_an_link_speed <= 4'd0;
      cfg_start_vf_index <= 11'd0;
      cfg_msi_address <= 64'd0;
      cfg_msi_mask <= 32'd0;
      cfg_send_f_err <= 1'd0;
      cfg_send_nf_err <= 1'd0;
      cfg_send_cor_err <= 1'd0;
      cfg_aer_irq_msg_num <= 5'd0;
      cfg_msi_ext_data_en <= 1'd0;
      cfg_msix_func_mask <= 1'd0;
      cfg_msix_enable <= 1'd0;
      cfg_multiple_msi_enable <= 3'd0;
      cfg_64bit_msi <= 1'd0;
      cfg_msi_enable <= 1'd0;
      cfg_msi_data <= 32'd0;
      cfg_aer_uncor_err_mask <= 32'd0;
      cfg_aer_corr_err_mask <= 32'd0;
      cfg_aer_uncor_err_severity <= 32'd0;
      cfg_acs_egress_ctrl_vec <= 8'd0;
      cfg_acs_func_grp_en <= 1'd0;
      cfg_acs_p2p_direct_tranl_en <= 1'd0;
      cfg_acs_egress_ctrl_en <= 1'd0;
      cfg_acs_up_forward_en <= 1'd0;
      cfg_acs_p2p_compl_redirect_en <= 1'd0;
      cfg_acs_p2p_req_redirect_en <= 1'd0;
      cfg_acs_at_blocking_en <= 1'd0;
      cfg_acs_validation_en <= 1'd0;
      cfg_10b_tag_req_en <= 1'd0;
      cfg_vf_10b_tag_req_en <= 1'd0;
      cfg_prs_response_failure <= 1'd0;
      cfg_prs_uprgi <= 1'd0;
      cfg_prs_stopped <= 1'd0;
      cfg_prs_reset <= 1'd0;
      cfg_prs_enable <= 1'd0;
      cfg_ari_func_grp <= 3'd0;
      cfg_prs_outstanding_allocation <= 32'd0;
      cfg_disable_ltr_clr_msg <= 1'd0;
      cfg_ltr_m_en <= 1'd0;
      cfg_fc_ph_cdts_inf <= 1'd0;
      cfg_fc_pd_cdts_inf <= 1'd0;
      cfg_fc_ch_cdts_inf <= 1'd0;
      cfg_fc_cd_cdts_inf <= 1'd0;
      cfg_end2end_tlp_pfx_blck <= 1'd0;
      cfg_pf_pasid_en <= 1'd0;
      cfg_pf_pasid_execute_perm_en <= 1'd0;
      cfg_pf_pasid_priv_mode_en <= 1'd0;
      cfg_atten_button_pressed_en <= 1'd0;
      cfg_cfg_pwr_fault_det_en <= 1'd0;
      cfg_mrl_sensor_chged_en <= 1'd0;
      cfg_pre_det_chged_en <= 1'd0;
      cfg_hp_int_en <= 1'd0;
      cfg_cmd_cpled_int_en <= 1'd0;
      cfg_dll_state_change_en <= 1'd0;
      cfg_hp_slot_ctrl_access <= 1'd0;
      cfg_br_ctrl_serren <= 1'd0;
      cfg_ltr_max_latency <= 32'd0;
      cfg_tc_enable <= 8'd0;
      cfg_an_link_width <= 6'd0;
    end else if (tl_cfg_func == 3'd0) begin
      case (tl_cfg_add)
        5'h00: begin
          cfg_memory_space_en <= tl_cfg_ctl[15];
          cfg_ido_cpl_en <= tl_cfg_ctl[14];
          cfg_perr_en <= tl_cfg_ctl[13];
          cfg_serr_en <= tl_cfg_ctl[12];
          cfg_fatal_err_rpt_en <= tl_cfg_ctl[11];
          cfg_nonfatal_err_rpt_en <= tl_cfg_ctl[10];
          cfg_corr_err_rpt_en <= tl_cfg_ctl[9];
          cfg_unsupported_req_rpt_en <= tl_cfg_ctl[8];
          cfg_bus_master_en <= tl_cfg_ctl[7];
          cfg_ext_tag_en <= tl_cfg_ctl[6];
          cfg_max_read_request_size <= tl_cfg_ctl[5:3];
          cfg_max_payload_size <= tl_cfg_ctl[2:0];
        end
        5'h01: begin
          cfg_ido_request_en <= tl_cfg_ctl[15];
          cfg_no_snoop_en <= tl_cfg_ctl[14];
          cfg_relaxed_ordering_en <= tl_cfg_ctl[13];
          cfg_device_num <= tl_cfg_ctl[12:8];
          cfg_bus_num <= tl_cfg_ctl[7:0];
        end
        5'h02: begin
          cfg_pm_no_soft_rst <= tl_cfg_ctl[15];
          cfg_rcb_ctrl <= tl_cfg_ctl[14];
          cfg_irq_disable <= tl_cfg_ctl[13];
          cfg_pcie_cap_irq_msg_num <= tl_cfg_ctl[12:8];
          cfg_sys_pwr_ctrl <= tl_cfg_ctl[4];
          cfg_sys_atten_ind_ctrl <= tl_cfg_ctl[3:2];
          cfg_sys_pwr_ind_ctrl <= tl_cfg_ctl[1:0];
        end
        5'h03: begin
          cfg_num_vf <= tl_cfg_ctl[15:0];
        end
        5'h04: begin
          cfg_atomic_egress_block <= tl_cfg_ctl[14];
          cfg_ats_stu <= tl_cfg_ctl[13:9];
          cfg_ats_cache_en <= tl_cfg_ctl[8];
          cfg_ari_forward_en <= tl_cfg_ctl[7];
          cfg_atomic_request_en <= tl_cfg_ctl[6];
          cfg_tph_st_mode <= tl_cfg_ctl[5:3];
          cfg_tph_en <= tl_cfg_ctl[2:1];
          cfg_vf_en <= tl_cfg_ctl[0];
        end
        5'h05: begin
          cfg_an_link_speed <= tl_cfg_ctl[15:12];
          cfg_start_vf_index <= tl_cfg_ctl[11:1];
        end
        5'h06: begin
          cfg_msi_address[15:0] <= tl_cfg_ctl[15:0];
        end
        5'h07: begin
          cfg_msi_address[31:16] <= tl_cfg_ctl[15:0];
        end
        5'h08: begin
          cfg_msi_address[47:32] <= tl_cfg_ctl[15:0];
        end
        5'h09: begin
          cfg_msi_address[63:48] <= tl_cfg_ctl[15:0];
        end
        5'h0A: begin
          cfg_msi_mask[15:0] <= tl_cfg_ctl[15:0];
        end
        5'h0B: begin
          cfg_msi_mask[31:16] <= tl_cfg_ctl[15:0];
        end
        5'h0C: begin
          cfg_send_f_err <= tl_cfg_ctl[15];
          cfg_send_nf_err <= tl_cfg_ctl[14];
          cfg_send_cor_err <= tl_cfg_ctl[13];
          cfg_aer_irq_msg_num <= tl_cfg_ctl[12:8];
          cfg_msi_ext_data_en <= tl_cfg_ctl[7];
          cfg_msix_func_mask <= tl_cfg_ctl[6];
          cfg_msix_enable <= tl_cfg_ctl[5];
          cfg_multiple_msi_enable <= tl_cfg_ctl[4:2];
          cfg_64bit_msi <= tl_cfg_ctl[1];
          cfg_msi_enable <= tl_cfg_ctl[0];
        end
        5'h0D: begin
          cfg_msi_data[15:0] <= tl_cfg_ctl[15:0];
        end
        5'h0E: begin
          cfg_aer_uncor_err_mask[15:0] <= tl_cfg_ctl[15:0];
        end
        5'h10: begin
          cfg_aer_corr_err_mask[15:0] <= tl_cfg_ctl[15:0];
        end
        5'h12: begin
          cfg_aer_uncor_err_severity[15:0] <= tl_cfg_ctl[15:0];
        end
        5'h14: begin
          cfg_acs_egress_ctrl_vec <= tl_cfg_ctl[15:8];
          cfg_acs_func_grp_en <= tl_cfg_ctl[7];
          cfg_acs_p2p_direct_tranl_en <= tl_cfg_ctl[6];
          cfg_acs_egress_ctrl_en <= tl_cfg_ctl[5];
          cfg_acs_up_forward_en <= tl_cfg_ctl[4];
          cfg_acs_p2p_compl_redirect_en <= tl_cfg_ctl[3];
          cfg_acs_p2p_req_redirect_en <= tl_cfg_ctl[2];
          cfg_acs_at_blocking_en <= tl_cfg_ctl[1];
          cfg_acs_validation_en <= tl_cfg_ctl[0];
        end
        5'h15: begin
          cfg_10b_tag_req_en <= tl_cfg_ctl[14];
          cfg_vf_10b_tag_req_en <= tl_cfg_ctl[13];
          cfg_prs_response_failure <= tl_cfg_ctl[12];
          cfg_prs_uprgi <= tl_cfg_ctl[11];
          cfg_prs_stopped <= tl_cfg_ctl[10];
          cfg_prs_reset <= tl_cfg_ctl[9];
          cfg_prs_enable <= tl_cfg_ctl[8];
          cfg_ari_func_grp <= tl_cfg_ctl[2:0];
        end
        5'h16: begin
          cfg_prs_outstanding_allocation[15:0] <= tl_cfg_ctl[15:0];
        end
        5'h17: begin
          cfg_prs_outstanding_allocation[31:16] <= tl_cfg_ctl[15:0];
        end
        5'h18: begin
          cfg_disable_ltr_clr_msg <= tl_cfg_ctl[9];
          cfg_ltr_m_en <= tl_cfg_ctl[8];
          cfg_fc_ph_cdts_inf <= tl_cfg_ctl[7];
          cfg_fc_pd_cdts_inf <= tl_cfg_ctl[6];
          cfg_fc_ch_cdts_inf <= tl_cfg_ctl[5];
          cfg_fc_cd_cdts_inf <= tl_cfg_ctl[4];
          cfg_end2end_tlp_pfx_blck <= tl_cfg_ctl[3];
          cfg_pf_pasid_en <= tl_cfg_ctl[2];
          cfg_pf_pasid_execute_perm_en <= tl_cfg_ctl[1];
          cfg_pf_pasid_priv_mode_en <= tl_cfg_ctl[0];
        end
        5'h19: begin
          cfg_atten_button_pressed_en <= tl_cfg_ctl[8];
          cfg_cfg_pwr_fault_det_en <= tl_cfg_ctl[7];
          cfg_mrl_sensor_chged_en <= tl_cfg_ctl[6];
          cfg_pre_det_chged_en <= tl_cfg_ctl[5];
          cfg_hp_int_en <= tl_cfg_ctl[4];
          cfg_cmd_cpled_int_en <= tl_cfg_ctl[3];
          cfg_dll_state_change_en <= tl_cfg_ctl[2];
          cfg_hp_slot_ctrl_access <= tl_cfg_ctl[1];
          cfg_br_ctrl_serren <= tl_cfg_ctl[0];
        end
        5'h1A: begin
          cfg_ltr_max_latency[15:0] <= tl_cfg_ctl[15:0];
        end
        5'h1B: begin
          cfg_ltr_max_latency[31:16] <= tl_cfg_ctl[15:0];
        end
        5'h1C: begin
          cfg_tc_enable <= tl_cfg_ctl[15:8];
          cfg_an_link_width <= tl_cfg_ctl[5:0];
        end
        5'h1D: begin
          cfg_msi_data[31:16] <= tl_cfg_ctl[15:0];
        end
        default: ;
      endcase
    end
  end
endmodule
