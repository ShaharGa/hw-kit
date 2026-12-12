module udp_ip_tx_64 (
  input clk, input rst,
  input s_udp_hdr_valid, output s_udp_hdr_ready,
  input [47:0] s_eth_dest_mac, input [47:0] s_eth_src_mac, input [15:0] s_eth_type,
  input [3:0] s_ip_version, input [3:0] s_ip_ihl, input [5:0] s_ip_dscp, input [1:0] s_ip_ecn,
  input [15:0] s_ip_identification, input [2:0] s_ip_flags, input [12:0] s_ip_fragment_offset,
  input [7:0] s_ip_ttl, input [7:0] s_ip_protocol, input [15:0] s_ip_header_checksum,
  input [31:0] s_ip_source_ip, input [31:0] s_ip_dest_ip,
  input [15:0] s_udp_source_port, input [15:0] s_udp_dest_port, input [15:0] s_udp_length, input [15:0] s_udp_checksum,
  input [63:0] s_udp_payload_axis_tdata, input [7:0] s_udp_payload_axis_tkeep, input s_udp_payload_axis_tvalid,
  output s_udp_payload_axis_tready, input s_udp_payload_axis_tlast, input s_udp_payload_axis_tuser,
  output m_ip_hdr_valid, input m_ip_hdr_ready,
  output [47:0] m_eth_dest_mac, output [47:0] m_eth_src_mac, output [15:0] m_eth_type,
  output [3:0] m_ip_version, output [3:0] m_ip_ihl, output [5:0] m_ip_dscp, output [1:0] m_ip_ecn,
  output [15:0] m_ip_length, output [15:0] m_ip_identification, output [2:0] m_ip_flags,
  output [12:0] m_ip_fragment_offset, output [7:0] m_ip_ttl, output [7:0] m_ip_protocol,
  output [15:0] m_ip_header_checksum, output [31:0] m_ip_source_ip, output [31:0] m_ip_dest_ip,
  output [63:0] m_ip_payload_axis_tdata, output [7:0] m_ip_payload_axis_tkeep, output m_ip_payload_axis_tvalid,
  input m_ip_payload_axis_tready, output m_ip_payload_axis_tlast, output m_ip_payload_axis_tuser,
  output busy, output error_payload_early_termination
);
  localparam IDLE=3'd0, WRITE_HEADER=3'd1, WRITE_PAYLOAD=3'd2, WRITE_PAYLOAD_LAST=3'd3, WAIT_LAST=3'd4;

  function [3:0] keep2count; input [7:0] k;
    begin
      if (!k[0]) keep2count = 4'd0; else if (!k[1]) keep2count = 4'd1; else if (!k[2]) keep2count = 4'd2;
      else if (!k[3]) keep2count = 4'd3; else if (!k[4]) keep2count = 4'd4; else if (!k[5]) keep2count = 4'd5;
      else if (!k[6]) keep2count = 4'd6; else if (!k[7]) keep2count = 4'd7; else keep2count = 4'd8;
    end
  endfunction
  function [7:0] count2keep; input [3:0] c;
    case (c)
      4'd0: count2keep = 8'h00; 4'd1: count2keep = 8'h01; 4'd2: count2keep = 8'h03; 4'd3: count2keep = 8'h07;
      4'd4: count2keep = 8'h0f; 4'd5: count2keep = 8'h1f; 4'd6: count2keep = 8'h3f; 4'd7: count2keep = 8'h7f;
      default: count2keep = 8'hff;
    endcase
  endfunction

  reg [2:0] state_reg = 3'd0, state_next;
  reg hdr_ready_reg = 0, hdr_ready_next;
  reg pl_ready_reg = 0, pl_ready_next;
  reg hv_reg = 0, hv_next;
  reg busy_reg = 0, err_reg = 0, err_next;
  reg [15:0] wc_reg = 0, wc_next;
  reg store_hdr, store_last;
  reg [63:0] lw_data = 0; reg [7:0] lw_keep = 0;
  reg [47:0] dest_reg = 0, src_reg = 0; reg [15:0] type_reg = 0;
  reg [3:0] ver_reg = 0, ihl_reg = 0; reg [5:0] dscp_reg = 0; reg [1:0] ecn_reg = 0;
  reg [15:0] len_reg = 0, id_reg = 0; reg [2:0] flags_reg = 0; reg [12:0] frag_reg = 0;
  reg [7:0] ttl_reg = 0, proto_reg = 0; reg [15:0] csum_reg = 0; reg [31:0] sip_reg = 0, dip_reg = 0;
  reg [15:0] usp_reg = 0, udp_reg = 0, ulen_reg = 0, ucs_reg = 0;
  reg [63:0] b_data; reg [7:0] b_keep; reg b_valid, b_last, b_user;

  reg int_ready = 0;
  reg [63:0] o_data = 0, t_data = 0; reg [7:0] o_keep = 0, t_keep = 0;
  reg o_valid = 0, t_valid = 0, o_last = 0, t_last = 0, o_user = 0, t_user = 0;
  wire int_ready_early = m_ip_payload_axis_tready | (~o_valid & ~t_valid);

  always @(*) begin
    state_next = IDLE; hdr_ready_next = 1'b0; pl_ready_next = 1'b0; store_hdr = 1'b0; store_last = 1'b0;
    wc_next = wc_reg; hv_next = hv_reg & ~m_ip_hdr_ready; err_next = 1'b0;
    b_data = 64'd0; b_keep = 8'd0; b_valid = 1'b0; b_last = 1'b0; b_user = 1'b0;
    case (state_reg)
      IDLE: begin
        hdr_ready_next = ~hv_next;
        wc_next = s_udp_length - 16'd8;
        if (hdr_ready_reg & s_udp_hdr_valid) begin
          store_hdr = 1'b1; hdr_ready_next = 1'b0; hv_next = 1'b1; state_next = WRITE_HEADER;
          if (int_ready) begin
            b_data = {s_udp_checksum[7:0], s_udp_checksum[15:8], s_udp_length[7:0], s_udp_length[15:8],
                      s_udp_dest_port[7:0], s_udp_dest_port[15:8], s_udp_source_port[7:0], s_udp_source_port[15:8]};
            b_keep = 8'hff; b_valid = 1'b1; pl_ready_next = int_ready_early; state_next = WRITE_PAYLOAD;
          end
        end else state_next = IDLE;
      end
      WRITE_HEADER: begin
        if (int_ready) begin
          b_data = {ucs_reg[7:0], ucs_reg[15:8], ulen_reg[7:0], ulen_reg[15:8],
                    udp_reg[7:0], udp_reg[15:8], usp_reg[7:0], usp_reg[15:8]};
          b_keep = 8'hff; b_valid = 1'b1; pl_ready_next = int_ready_early; state_next = WRITE_PAYLOAD;
        end else state_next = WRITE_HEADER;
      end
      WRITE_PAYLOAD: begin
        pl_ready_next = int_ready_early;
        b_data = s_udp_payload_axis_tdata; b_keep = s_udp_payload_axis_tkeep;
        b_last = s_udp_payload_axis_tlast; b_user = s_udp_payload_axis_tuser;
        store_last = 1'b1; state_next = WRITE_PAYLOAD;
        if (int_ready & s_udp_payload_axis_tvalid) begin
          wc_next = wc_reg - 16'd8; b_valid = 1'b1;
          if (wc_reg <= 16'd8) begin
            b_keep = count2keep(wc_reg[3:0]);
            if (s_udp_payload_axis_tlast) begin
              if ({12'd0, keep2count(s_udp_payload_axis_tkeep)} < wc_reg) begin err_next = 1'b1; b_user = 1'b1; end
              pl_ready_next = 1'b0; hdr_ready_next = ~hv_next; state_next = IDLE;
            end else begin
              b_valid = 1'b0; state_next = WRITE_PAYLOAD_LAST;
            end
          end else if (s_udp_payload_axis_tlast) begin
            err_next = 1'b1; b_user = 1'b1; pl_ready_next = 1'b0; hdr_ready_next = ~hv_next; state_next = IDLE;
          end
        end
      end
      WRITE_PAYLOAD_LAST: begin
        pl_ready_next = int_ready_early;
        b_data = lw_data; b_keep = lw_keep; b_last = s_udp_payload_axis_tlast; b_user = s_udp_payload_axis_tuser;
        if (pl_ready_reg & s_udp_payload_axis_tvalid & s_udp_payload_axis_tlast) begin
          hdr_ready_next = ~hv_next; pl_ready_next = 1'b0; b_valid = 1'b1; state_next = IDLE;
        end else state_next = WRITE_PAYLOAD_LAST;
      end
      WAIT_LAST: begin
        pl_ready_next = 1'b1;
        if (s_udp_payload_axis_tvalid & s_udp_payload_axis_tlast) begin
          hdr_ready_next = ~hv_next; pl_ready_next = 1'b0; state_next = IDLE;
        end else state_next = WAIT_LAST;
      end
      default: state_next = IDLE;
    endcase
  end

  always @(posedge clk) begin
    if (rst) begin
      state_reg <= IDLE; hdr_ready_reg <= 1'b0; pl_ready_reg <= 1'b0; hv_reg <= 1'b0; busy_reg <= 1'b0; err_reg <= 1'b0;
    end else begin
      state_reg <= state_next; hdr_ready_reg <= hdr_ready_next; pl_ready_reg <= pl_ready_next;
      hv_reg <= hv_next; err_reg <= err_next; busy_reg <= (state_next != IDLE);
    end
    wc_reg <= wc_next;
    if (store_last) begin lw_data <= b_data; lw_keep <= b_keep; end
    if (store_hdr) begin
      dest_reg <= s_eth_dest_mac; src_reg <= s_eth_src_mac; type_reg <= s_eth_type;
      ver_reg <= s_ip_version; ihl_reg <= s_ip_ihl; dscp_reg <= s_ip_dscp; ecn_reg <= s_ip_ecn;
      len_reg <= s_udp_length + 16'd20; id_reg <= s_ip_identification; flags_reg <= s_ip_flags;
      frag_reg <= s_ip_fragment_offset; ttl_reg <= s_ip_ttl; proto_reg <= s_ip_protocol;
      csum_reg <= s_ip_header_checksum; sip_reg <= s_ip_source_ip; dip_reg <= s_ip_dest_ip;
      usp_reg <= s_udp_source_port; udp_reg <= s_udp_dest_port; ulen_reg <= s_udp_length; ucs_reg <= s_udp_checksum;
    end
  end

  always @(posedge clk) begin
    if (rst) begin
      o_valid <= 1'b0; t_valid <= 1'b0; int_ready <= 1'b0;
    end else begin
      int_ready <= int_ready_early;
      if (int_ready) begin
        if (m_ip_payload_axis_tready | ~o_valid) o_valid <= b_valid; else t_valid <= b_valid;
      end else if (m_ip_payload_axis_tready) begin
        o_valid <= t_valid; t_valid <= 1'b0;
      end
    end
    if (int_ready) begin
      if (m_ip_payload_axis_tready | ~o_valid) begin o_data <= b_data; o_keep <= b_keep; o_last <= b_last; o_user <= b_user; end
      else begin t_data <= b_data; t_keep <= b_keep; t_last <= b_last; t_user <= b_user; end
    end else if (m_ip_payload_axis_tready) begin
      o_data <= t_data; o_keep <= t_keep; o_last <= t_last; o_user <= t_user;
    end
  end

  assign s_udp_hdr_ready = hdr_ready_reg; assign s_udp_payload_axis_tready = pl_ready_reg;
  assign m_ip_hdr_valid = hv_reg; assign busy = busy_reg; assign error_payload_early_termination = err_reg;
  assign m_eth_dest_mac = dest_reg; assign m_eth_src_mac = src_reg; assign m_eth_type = type_reg;
  assign m_ip_version = ver_reg; assign m_ip_ihl = ihl_reg; assign m_ip_dscp = dscp_reg; assign m_ip_ecn = ecn_reg;
  assign m_ip_length = len_reg; assign m_ip_identification = id_reg; assign m_ip_flags = flags_reg;
  assign m_ip_fragment_offset = frag_reg; assign m_ip_ttl = ttl_reg; assign m_ip_protocol = proto_reg;
  assign m_ip_header_checksum = csum_reg; assign m_ip_source_ip = sip_reg; assign m_ip_dest_ip = dip_reg;
  assign m_ip_payload_axis_tdata = o_data; assign m_ip_payload_axis_tkeep = o_keep; assign m_ip_payload_axis_tvalid = o_valid;
  assign m_ip_payload_axis_tlast = o_last; assign m_ip_payload_axis_tuser = o_user;
endmodule
