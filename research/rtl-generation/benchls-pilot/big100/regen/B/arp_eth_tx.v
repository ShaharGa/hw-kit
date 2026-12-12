module arp_eth_tx #(
  parameter DATA_WIDTH = 8,
  parameter KEEP_ENABLE = 0,
  parameter KEEP_WIDTH = 1
) (
  input clk, input rst,
  input s_frame_valid, output reg s_frame_ready,
  input [47:0] s_eth_dest_mac, input [47:0] s_eth_src_mac, input [15:0] s_eth_type,
  input [15:0] s_arp_htype, input [15:0] s_arp_ptype, input [15:0] s_arp_oper,
  input [47:0] s_arp_sha, input [31:0] s_arp_spa, input [47:0] s_arp_tha, input [31:0] s_arp_tpa,
  output reg m_eth_hdr_valid, input m_eth_hdr_ready,
  output reg [47:0] m_eth_dest_mac, output reg [47:0] m_eth_src_mac, output reg [15:0] m_eth_type,
  output [7:0] m_eth_payload_axis_tdata,
  output [0:0] m_eth_payload_axis_tkeep,
  output m_eth_payload_axis_tvalid,
  input m_eth_payload_axis_tready,
  output m_eth_payload_axis_tlast,
  output m_eth_payload_axis_tuser,
  output reg busy
);
  reg send, send_n; reg [4:0] ptr, ptr_n; reg hv_n;
  reg rdy_int;
  reg [15:0] htype, ptype, oper; reg [47:0] sha, tha; reg [31:0] spa, tpa;
  reg out_v, out_l, tmp_v, tmp_l; reg [7:0] out_d, tmp_d;
  reg iv, il; reg [7:0] id; reg [7:0] hb;
  wire store = s_frame_ready & s_frame_valid;
  wire tready = m_eth_payload_axis_tready;
  always @(*) begin
    case (ptr)
      5'd0: hb = htype[15:8]; 5'd1: hb = htype[7:0];
      5'd2: hb = ptype[15:8]; 5'd3: hb = ptype[7:0];
      5'd4: hb = 8'h06; 5'd5: hb = 8'h04;
      5'd6: hb = oper[15:8]; 5'd7: hb = oper[7:0];
      5'd8: hb = sha[47:40]; 5'd9: hb = sha[39:32]; 5'd10: hb = sha[31:24];
      5'd11: hb = sha[23:16]; 5'd12: hb = sha[15:8]; 5'd13: hb = sha[7:0];
      5'd14: hb = spa[31:24]; 5'd15: hb = spa[23:16]; 5'd16: hb = spa[15:8]; 5'd17: hb = spa[7:0];
      5'd18: hb = tha[47:40]; 5'd19: hb = tha[39:32]; 5'd20: hb = tha[31:24];
      5'd21: hb = tha[23:16]; 5'd22: hb = tha[15:8]; 5'd23: hb = tha[7:0];
      5'd24: hb = tpa[31:24]; 5'd25: hb = tpa[23:16]; 5'd26: hb = tpa[15:8]; 5'd27: hb = tpa[7:0];
      default: hb = 8'd0;
    endcase
  end
  always @(*) begin
    send_n = send; ptr_n = ptr; hv_n = m_eth_hdr_valid & ~m_eth_hdr_ready;
    iv = 1'b0; id = 8'd0; il = 1'b0;
    if (store) begin hv_n = 1'b1; ptr_n = 5'd0; send_n = 1'b1; end
    if (rdy_int & send) begin
      ptr_n = ptr + 5'd1; iv = 1'b1; id = hb;
      if (ptr == 5'd27) begin il = 1'b1; send_n = 1'b0; end
    end
  end
  always @(posedge clk) begin
    send <= send_n; ptr <= ptr_n; m_eth_hdr_valid <= hv_n; busy <= send_n;
    s_frame_ready <= ~hv_n & ~send_n;
    rdy_int <= tready | (~tmp_v & ~out_v);
    if (store) begin
      m_eth_dest_mac <= s_eth_dest_mac; m_eth_src_mac <= s_eth_src_mac; m_eth_type <= s_eth_type;
      htype <= s_arp_htype; ptype <= s_arp_ptype; oper <= s_arp_oper;
      sha <= s_arp_sha; spa <= s_arp_spa; tha <= s_arp_tha; tpa <= s_arp_tpa;
    end
    if (rdy_int) begin
      if (tready | ~out_v) begin out_v <= iv; out_d <= id; out_l <= il; end
      else begin tmp_v <= iv; tmp_d <= id; tmp_l <= il; end
    end else if (tready) begin
      out_v <= tmp_v; out_d <= tmp_d; out_l <= tmp_l; tmp_v <= 1'b0;
    end
    if (rst) begin
      send <= 1'b0; ptr <= 5'd0; s_frame_ready <= 1'b0; m_eth_hdr_valid <= 1'b0; busy <= 1'b0;
      rdy_int <= 1'b0; out_v <= 1'b0; tmp_v <= 1'b0;
    end
  end
  assign m_eth_payload_axis_tdata = out_d;
  assign m_eth_payload_axis_tkeep = 1'b1;
  assign m_eth_payload_axis_tvalid = out_v;
  assign m_eth_payload_axis_tlast = out_l;
  assign m_eth_payload_axis_tuser = 1'b0;
endmodule
