module arp_eth_tx #(
  parameter DATA_WIDTH = 8, parameter KEEP_ENABLE = 0, parameter KEEP_WIDTH = 1
) (
  input clk, input rst,
  input s_frame_valid, output s_frame_ready,
  input [47:0] s_eth_dest_mac, input [47:0] s_eth_src_mac, input [15:0] s_eth_type,
  input [15:0] s_arp_htype, input [15:0] s_arp_ptype, input [15:0] s_arp_oper,
  input [47:0] s_arp_sha, input [31:0] s_arp_spa, input [47:0] s_arp_tha, input [31:0] s_arp_tpa,
  output m_eth_hdr_valid, input m_eth_hdr_ready,
  output [47:0] m_eth_dest_mac, output [47:0] m_eth_src_mac, output [15:0] m_eth_type,
  output [7:0] m_eth_payload_axis_tdata, output m_eth_payload_axis_tkeep,
  output m_eth_payload_axis_tvalid, input m_eth_payload_axis_tready,
  output m_eth_payload_axis_tlast, output m_eth_payload_axis_tuser,
  output busy
);
  reg send_reg = 1'b0, send_next;
  reg [4:0] ptr_reg = 5'd0, ptr_next;
  reg s_frame_ready_reg = 1'b0, s_frame_ready_next;
  reg hv_reg = 1'b0, hv_next;
  reg busy_reg = 1'b0;
  reg [47:0] dest_reg = 0, src_reg = 0; reg [15:0] type_reg = 0;
  reg [15:0] htype_reg = 0, ptype_reg = 0, oper_reg = 0;
  reg [47:0] sha_reg = 0, tha_reg = 0; reg [31:0] spa_reg = 0, tpa_reg = 0;
  reg [7:0] b_data; reg b_valid, b_last, b_user;
  reg store;
  reg int_ready = 1'b0;

  always @(*) begin
    send_next = send_reg; ptr_next = ptr_reg; hv_next = hv_reg & ~m_eth_hdr_ready;
    b_data = 8'd0; b_valid = 1'b0; b_last = 1'b0; b_user = 1'b0; store = 1'b0;
    if (s_frame_ready_reg & s_frame_valid) begin
      store = 1'b1; hv_next = 1'b1; ptr_next = 5'd0; send_next = 1'b1;
    end
    if (int_ready & send_reg) begin
      ptr_next = ptr_reg + 5'd1; b_valid = 1'b1;
      case (ptr_reg)
        5'd0: b_data = htype_reg[15:8];  5'd1: b_data = htype_reg[7:0];
        5'd2: b_data = ptype_reg[15:8];  5'd3: b_data = ptype_reg[7:0];
        5'd4: b_data = 8'd6;             5'd5: b_data = 8'd4;
        5'd6: b_data = oper_reg[15:8];   5'd7: b_data = oper_reg[7:0];
        5'd8: b_data = sha_reg[47:40];   5'd9: b_data = sha_reg[39:32];
        5'd10: b_data = sha_reg[31:24];  5'd11: b_data = sha_reg[23:16];
        5'd12: b_data = sha_reg[15:8];   5'd13: b_data = sha_reg[7:0];
        5'd14: b_data = spa_reg[31:24];  5'd15: b_data = spa_reg[23:16];
        5'd16: b_data = spa_reg[15:8];   5'd17: b_data = spa_reg[7:0];
        5'd18: b_data = tha_reg[47:40];  5'd19: b_data = tha_reg[39:32];
        5'd20: b_data = tha_reg[31:24];  5'd21: b_data = tha_reg[23:16];
        5'd22: b_data = tha_reg[15:8];   5'd23: b_data = tha_reg[7:0];
        5'd24: b_data = tpa_reg[31:24];  5'd25: b_data = tpa_reg[23:16];
        5'd26: b_data = tpa_reg[15:8];   5'd27: b_data = tpa_reg[7:0];
        default: b_data = 8'd0;
      endcase
      if (ptr_reg == 5'd27) begin b_last = 1'b1; send_next = 1'b0; end
    end
    s_frame_ready_next = ~hv_next & ~send_next;
  end

  always @(posedge clk) begin
    if (rst) begin
      send_reg <= 1'b0; ptr_reg <= 5'd0; s_frame_ready_reg <= 1'b0; hv_reg <= 1'b0; busy_reg <= 1'b0;
    end else begin
      send_reg <= send_next; ptr_reg <= ptr_next; s_frame_ready_reg <= s_frame_ready_next;
      hv_reg <= hv_next; busy_reg <= send_next;
    end
    if (store) begin
      dest_reg <= s_eth_dest_mac; src_reg <= s_eth_src_mac; type_reg <= s_eth_type;
      htype_reg <= s_arp_htype; ptype_reg <= s_arp_ptype; oper_reg <= s_arp_oper;
      sha_reg <= s_arp_sha; spa_reg <= s_arp_spa; tha_reg <= s_arp_tha; tpa_reg <= s_arp_tpa;
    end
  end

  assign s_frame_ready = s_frame_ready_reg; assign m_eth_hdr_valid = hv_reg; assign busy = busy_reg;
  assign m_eth_dest_mac = dest_reg; assign m_eth_src_mac = src_reg; assign m_eth_type = type_reg;

  reg [7:0] o_data = 0, t_data = 0; reg o_valid = 0, t_valid = 0, o_last = 0, t_last = 0, o_user = 0, t_user = 0;
  wire int_ready_early = m_eth_payload_axis_tready | (~o_valid & ~t_valid);
  always @(posedge clk) begin
    if (rst) begin
      o_valid <= 1'b0; t_valid <= 1'b0; int_ready <= 1'b0;
    end else begin
      int_ready <= int_ready_early;
      if (int_ready) begin
        if (m_eth_payload_axis_tready | ~o_valid) o_valid <= b_valid;
        else t_valid <= b_valid;
      end else if (m_eth_payload_axis_tready) begin
        o_valid <= t_valid; t_valid <= 1'b0;
      end
    end
    if (int_ready) begin
      if (m_eth_payload_axis_tready | ~o_valid) begin o_data <= b_data; o_last <= b_last; o_user <= b_user; end
      else begin t_data <= b_data; t_last <= b_last; t_user <= b_user; end
    end else if (m_eth_payload_axis_tready) begin
      o_data <= t_data; o_last <= t_last; o_user <= t_user;
    end
  end
  assign m_eth_payload_axis_tdata = o_data; assign m_eth_payload_axis_tvalid = o_valid;
  assign m_eth_payload_axis_tlast = o_last; assign m_eth_payload_axis_tuser = o_user;
  assign m_eth_payload_axis_tkeep = 1'b1;
endmodule
