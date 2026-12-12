module udp_ip_tx_64 (
  input clk, input rst,
  input s_udp_hdr_valid, output reg s_udp_hdr_ready,
  input [47:0] s_eth_dest_mac, input [47:0] s_eth_src_mac, input [15:0] s_eth_type,
  input [3:0] s_ip_version, input [3:0] s_ip_ihl, input [5:0] s_ip_dscp, input [1:0] s_ip_ecn,
  input [15:0] s_ip_identification, input [2:0] s_ip_flags, input [12:0] s_ip_fragment_offset,
  input [7:0] s_ip_ttl, input [7:0] s_ip_protocol, input [15:0] s_ip_header_checksum,
  input [31:0] s_ip_source_ip, input [31:0] s_ip_dest_ip,
  input [15:0] s_udp_source_port, input [15:0] s_udp_dest_port,
  input [15:0] s_udp_length, input [15:0] s_udp_checksum,
  input [63:0] s_udp_payload_axis_tdata, input [7:0] s_udp_payload_axis_tkeep,
  input s_udp_payload_axis_tvalid, output reg s_udp_payload_axis_tready,
  input s_udp_payload_axis_tlast, input s_udp_payload_axis_tuser,
  output reg m_ip_hdr_valid, input m_ip_hdr_ready,
  output reg [47:0] m_eth_dest_mac, output reg [47:0] m_eth_src_mac, output reg [15:0] m_eth_type,
  output reg [3:0] m_ip_version, output reg [3:0] m_ip_ihl, output reg [5:0] m_ip_dscp,
  output reg [1:0] m_ip_ecn, output reg [15:0] m_ip_length, output reg [15:0] m_ip_identification,
  output reg [2:0] m_ip_flags, output reg [12:0] m_ip_fragment_offset,
  output reg [7:0] m_ip_ttl, output reg [7:0] m_ip_protocol, output reg [15:0] m_ip_header_checksum,
  output reg [31:0] m_ip_source_ip, output reg [31:0] m_ip_dest_ip,
  output [63:0] m_ip_payload_axis_tdata, output [7:0] m_ip_payload_axis_tkeep,
  output m_ip_payload_axis_tvalid, input m_ip_payload_axis_tready,
  output m_ip_payload_axis_tlast, output m_ip_payload_axis_tuser,
  output reg busy, output reg error_payload_early_termination
);
  localparam IDLE=3'd0, WRITE_HEADER=3'd1, WRITE_PAYLOAD=3'd2, WRITE_PAYLOAD_LAST=3'd3, WAIT_LAST=3'd4;
  reg [2:0] state, state_n;
  reg hdr_ready_n, pl_ready_n, store_hdr, store_last, hv_n, err_n;
  reg [15:0] wc, wc_n, sport, dport, ulen, ucsum;
  reg [63:0] lw_data; reg [7:0] lw_keep;
  reg rdy_int;
  reg out_v, out_l, out_u, tmp_v, tmp_l, tmp_u;
  reg [63:0] out_d, tmp_d; reg [7:0] out_k, tmp_k;
  reg iv, il, iu; reg [63:0] id; reg [7:0] ik;
  wire mt = m_ip_payload_axis_tready;
  wire early = mt | (~tmp_v & ~out_v);
  wire tl = s_udp_payload_axis_tlast;
  wire [7:0] kp = s_udp_payload_axis_tkeep;
  reg [3:0] kc; reg [7:0] ckw;
  function [63:0] HW; input [15:0] a, b, c, d;
    HW = {d[7:0], d[15:8], c[7:0], c[15:8], b[7:0], b[15:8], a[7:0], a[15:8]};
  endfunction
  always @(*) begin
    if (!kp[0]) kc = 4'd0; else if (!kp[1]) kc = 4'd1; else if (!kp[2]) kc = 4'd2;
    else if (!kp[3]) kc = 4'd3; else if (!kp[4]) kc = 4'd4; else if (!kp[5]) kc = 4'd5;
    else if (!kp[6]) kc = 4'd6; else if (!kp[7]) kc = 4'd7; else kc = 4'd8;
    case (wc[3:0])
      4'd0: ckw = 8'h00; 4'd1: ckw = 8'h01; 4'd2: ckw = 8'h03; 4'd3: ckw = 8'h07;
      4'd4: ckw = 8'h0F; 4'd5: ckw = 8'h1F; 4'd6: ckw = 8'h3F; 4'd7: ckw = 8'h7F;
      default: ckw = 8'hFF;
    endcase
  end
  always @(*) begin
    state_n = IDLE; hdr_ready_n = 1'b0; pl_ready_n = 1'b0; store_hdr = 1'b0; store_last = 1'b0;
    wc_n = wc; hv_n = m_ip_hdr_valid & ~m_ip_hdr_ready; err_n = 1'b0;
    iv = 1'b0; id = 64'd0; ik = 8'd0; il = 1'b0; iu = 1'b0;
    case (state)
      IDLE: begin
        hdr_ready_n = ~hv_n; wc_n = s_udp_length - 16'd8;
        if (s_udp_hdr_ready & s_udp_hdr_valid) begin
          store_hdr = 1'b1; hdr_ready_n = 1'b0; hv_n = 1'b1; state_n = WRITE_HEADER;
          if (rdy_int) begin
            iv = 1'b1; ik = 8'hFF; pl_ready_n = early; state_n = WRITE_PAYLOAD;
            id = HW(s_udp_source_port, s_udp_dest_port, s_udp_length, s_udp_checksum);
          end
        end
      end
      WRITE_HEADER: begin
        state_n = WRITE_HEADER;
        if (rdy_int) begin
          iv = 1'b1; ik = 8'hFF; pl_ready_n = early; state_n = WRITE_PAYLOAD;
          id = HW(sport, dport, ulen, ucsum);
        end
      end
      WRITE_PAYLOAD: begin
        pl_ready_n = early; id = s_udp_payload_axis_tdata; ik = kp; il = tl;
        iu = s_udp_payload_axis_tuser; store_last = 1'b1; state_n = WRITE_PAYLOAD;
        if (rdy_int & s_udp_payload_axis_tvalid) begin
          wc_n = wc - 16'd8; iv = 1'b1;
          if (wc <= 16'd8) begin
            ik = ckw;
            if (tl) begin
              if ({1'b0, kc} < wc[4:0]) begin err_n = 1'b1; iu = 1'b1; end
              pl_ready_n = 1'b0; hdr_ready_n = ~hv_n; state_n = IDLE;
            end else begin
              iv = 1'b0; state_n = WRITE_PAYLOAD_LAST;
            end
          end else if (tl) begin
            err_n = 1'b1; iu = 1'b1;
            pl_ready_n = 1'b0; hdr_ready_n = ~hv_n; state_n = IDLE;
          end
        end
      end
      WRITE_PAYLOAD_LAST: begin
        pl_ready_n = early; id = lw_data; ik = lw_keep; il = tl; iu = s_udp_payload_axis_tuser;
        state_n = WRITE_PAYLOAD_LAST;
        if (s_udp_payload_axis_tready & s_udp_payload_axis_tvalid & tl) begin
          iv = 1'b1; pl_ready_n = 1'b0; hdr_ready_n = ~hv_n; state_n = IDLE;
        end
      end
      WAIT_LAST: begin
        pl_ready_n = 1'b1; state_n = WAIT_LAST;
        if (s_udp_payload_axis_tvalid & tl) begin
          pl_ready_n = 1'b0; hdr_ready_n = ~hv_n; state_n = IDLE;
        end
      end
      default: ;
    endcase
  end
  always @(posedge clk) begin
    state <= state_n; s_udp_hdr_ready <= hdr_ready_n; s_udp_payload_axis_tready <= pl_ready_n;
    m_ip_hdr_valid <= hv_n; busy <= (state_n != IDLE); error_payload_early_termination <= err_n;
    wc <= wc_n; rdy_int <= early;
    if (store_hdr) begin
      m_eth_dest_mac <= s_eth_dest_mac; m_eth_src_mac <= s_eth_src_mac; m_eth_type <= s_eth_type;
      m_ip_version <= s_ip_version; m_ip_ihl <= s_ip_ihl; m_ip_dscp <= s_ip_dscp; m_ip_ecn <= s_ip_ecn;
      m_ip_length <= s_udp_length + 16'd20; m_ip_identification <= s_ip_identification;
      m_ip_flags <= s_ip_flags; m_ip_fragment_offset <= s_ip_fragment_offset;
      m_ip_ttl <= s_ip_ttl; m_ip_protocol <= s_ip_protocol; m_ip_header_checksum <= s_ip_header_checksum;
      m_ip_source_ip <= s_ip_source_ip; m_ip_dest_ip <= s_ip_dest_ip;
      sport <= s_udp_source_port; dport <= s_udp_dest_port; ulen <= s_udp_length; ucsum <= s_udp_checksum;
    end
    if (store_last) begin lw_data <= id; lw_keep <= ik; end
    if (rdy_int) begin
      if (mt | ~out_v) begin out_v <= iv; out_d <= id; out_k <= ik; out_l <= il; out_u <= iu; end
      else begin tmp_v <= iv; tmp_d <= id; tmp_k <= ik; tmp_l <= il; tmp_u <= iu; end
    end else if (mt) begin
      out_v <= tmp_v; out_d <= tmp_d; out_k <= tmp_k; out_l <= tmp_l; out_u <= tmp_u; tmp_v <= 1'b0;
    end
    if (rst) begin
      state <= IDLE; s_udp_hdr_ready <= 1'b0; s_udp_payload_axis_tready <= 1'b0;
      m_ip_hdr_valid <= 1'b0; busy <= 1'b0; error_payload_early_termination <= 1'b0;
      rdy_int <= 1'b0; out_v <= 1'b0; tmp_v <= 1'b0;
    end
  end
  assign m_ip_payload_axis_tdata = out_d; assign m_ip_payload_axis_tkeep = out_k;
  assign m_ip_payload_axis_tvalid = out_v; assign m_ip_payload_axis_tlast = out_l;
  assign m_ip_payload_axis_tuser = out_u;
endmodule
