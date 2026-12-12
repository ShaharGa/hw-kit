module udp_ip_rx_64 (
    input  wire        clk,
    input  wire        rst,
    input  wire        s_ip_hdr_valid,
    output wire        s_ip_hdr_ready,
    input  wire [47:0] s_eth_dest_mac,
    input  wire [47:0] s_eth_src_mac,
    input  wire [15:0] s_eth_type,
    input  wire [3:0]  s_ip_version,
    input  wire [3:0]  s_ip_ihl,
    input  wire [5:0]  s_ip_dscp,
    input  wire [1:0]  s_ip_ecn,
    input  wire [15:0] s_ip_length,
    input  wire [15:0] s_ip_identification,
    input  wire [2:0]  s_ip_flags,
    input  wire [12:0] s_ip_fragment_offset,
    input  wire [7:0]  s_ip_ttl,
    input  wire [7:0]  s_ip_protocol,
    input  wire [15:0] s_ip_header_checksum,
    input  wire [31:0] s_ip_source_ip,
    input  wire [31:0] s_ip_dest_ip,
    input  wire [63:0] s_ip_payload_axis_tdata,
    input  wire [7:0]  s_ip_payload_axis_tkeep,
    input  wire        s_ip_payload_axis_tvalid,
    output wire        s_ip_payload_axis_tready,
    input  wire        s_ip_payload_axis_tlast,
    input  wire        s_ip_payload_axis_tuser,
    output wire        m_udp_hdr_valid,
    input  wire        m_udp_hdr_ready,
    output wire [47:0] m_eth_dest_mac,
    output wire [47:0] m_eth_src_mac,
    output wire [15:0] m_eth_type,
    output wire [3:0]  m_ip_version,
    output wire [3:0]  m_ip_ihl,
    output wire [5:0]  m_ip_dscp,
    output wire [1:0]  m_ip_ecn,
    output wire [15:0] m_ip_length,
    output wire [15:0] m_ip_identification,
    output wire [2:0]  m_ip_flags,
    output wire [12:0] m_ip_fragment_offset,
    output wire [7:0]  m_ip_ttl,
    output wire [7:0]  m_ip_protocol,
    output wire [15:0] m_ip_header_checksum,
    output wire [31:0] m_ip_source_ip,
    output wire [31:0] m_ip_dest_ip,
    output wire [15:0] m_udp_source_port,
    output wire [15:0] m_udp_dest_port,
    output wire [15:0] m_udp_length,
    output wire [15:0] m_udp_checksum,
    output wire [63:0] m_udp_payload_axis_tdata,
    output wire [7:0]  m_udp_payload_axis_tkeep,
    output wire        m_udp_payload_axis_tvalid,
    input  wire        m_udp_payload_axis_tready,
    output wire        m_udp_payload_axis_tlast,
    output wire        m_udp_payload_axis_tuser,
    output wire        busy,
    output wire        error_header_early_termination,
    output wire        error_payload_early_termination
);

localparam [2:0] STATE_IDLE = 3'd0, STATE_READ_HEADER = 3'd1, STATE_READ_PAYLOAD = 3'd2,
                 STATE_READ_PAYLOAD_LAST = 3'd3, STATE_WAIT_LAST = 3'd4;

reg [2:0] state_reg = 3'd0, state_next;
reg s_ip_hdr_ready_reg = 1'b0, s_ip_hdr_ready_next;
reg s_ip_payload_axis_tready_reg = 1'b0, s_ip_payload_axis_tready_next;
reg m_udp_hdr_valid_reg = 1'b0, m_udp_hdr_valid_next;
reg busy_reg = 1'b0;
reg error_header_early_termination_reg = 1'b0, error_header_early_termination_next;
reg error_payload_early_termination_reg = 1'b0, error_payload_early_termination_next;
reg [15:0] word_count_reg = 16'd0, word_count_next;
reg [63:0] last_word_data_reg = 64'd0;
reg [7:0]  last_word_keep_reg = 8'd0;

reg [47:0] m_eth_dest_mac_reg = 0;
reg [47:0] m_eth_src_mac_reg = 0;
reg [15:0] m_eth_type_reg = 0;
reg [3:0]  m_ip_version_reg = 0;
reg [3:0]  m_ip_ihl_reg = 0;
reg [5:0]  m_ip_dscp_reg = 0;
reg [1:0]  m_ip_ecn_reg = 0;
reg [15:0] m_ip_length_reg = 0;
reg [15:0] m_ip_identification_reg = 0;
reg [2:0]  m_ip_flags_reg = 0;
reg [12:0] m_ip_fragment_offset_reg = 0;
reg [7:0]  m_ip_ttl_reg = 0;
reg [7:0]  m_ip_protocol_reg = 0;
reg [15:0] m_ip_header_checksum_reg = 0;
reg [31:0] m_ip_source_ip_reg = 0;
reg [31:0] m_ip_dest_ip_reg = 0;
reg [15:0] m_udp_source_port_reg = 0;
reg [15:0] m_udp_dest_port_reg = 0;
reg [15:0] m_udp_length_reg = 0;
reg [15:0] m_udp_checksum_reg = 0;

reg store_ip_hdr;
reg store_udp_hdr;

reg [63:0] int_tdata;
reg [7:0]  int_tkeep;
reg        int_tvalid;
reg        int_tlast;
reg        int_tuser;
wire       int_tready_early;

reg [3:0] ones_cnt;
integer k;
reg stop;

wire in_xfer = s_ip_payload_axis_tready_reg & s_ip_payload_axis_tvalid;

assign s_ip_hdr_ready = s_ip_hdr_ready_reg;
assign s_ip_payload_axis_tready = s_ip_payload_axis_tready_reg;
assign m_udp_hdr_valid = m_udp_hdr_valid_reg;
assign m_eth_dest_mac = m_eth_dest_mac_reg;
assign m_eth_src_mac = m_eth_src_mac_reg;
assign m_eth_type = m_eth_type_reg;
assign m_ip_version = m_ip_version_reg;
assign m_ip_ihl = m_ip_ihl_reg;
assign m_ip_dscp = m_ip_dscp_reg;
assign m_ip_ecn = m_ip_ecn_reg;
assign m_ip_length = m_ip_length_reg;
assign m_ip_identification = m_ip_identification_reg;
assign m_ip_flags = m_ip_flags_reg;
assign m_ip_fragment_offset = m_ip_fragment_offset_reg;
assign m_ip_ttl = m_ip_ttl_reg;
assign m_ip_protocol = m_ip_protocol_reg;
assign m_ip_header_checksum = m_ip_header_checksum_reg;
assign m_ip_source_ip = m_ip_source_ip_reg;
assign m_ip_dest_ip = m_ip_dest_ip_reg;
assign m_udp_source_port = m_udp_source_port_reg;
assign m_udp_dest_port = m_udp_dest_port_reg;
assign m_udp_length = m_udp_length_reg;
assign m_udp_checksum = m_udp_checksum_reg;
assign busy = busy_reg;
assign error_header_early_termination = error_header_early_termination_reg;
assign error_payload_early_termination = error_payload_early_termination_reg;

always @* begin
    ones_cnt = 4'd0;
    stop = 1'b0;
    for (k = 0; k < 8; k = k + 1) begin
        if (!stop) begin
            if (s_ip_payload_axis_tkeep[k]) ones_cnt = ones_cnt + 4'd1;
            else stop = 1'b1;
        end
    end
end

always @* begin
    state_next = STATE_IDLE;
    s_ip_hdr_ready_next = 1'b0;
    s_ip_payload_axis_tready_next = 1'b0;
    store_ip_hdr = 1'b0;
    store_udp_hdr = 1'b0;
    word_count_next = word_count_reg;
    m_udp_hdr_valid_next = m_udp_hdr_valid_reg & ~m_udp_hdr_ready;
    error_header_early_termination_next = 1'b0;
    error_payload_early_termination_next = 1'b0;
    int_tdata = 64'd0;
    int_tkeep = 8'd0;
    int_tvalid = 1'b0;
    int_tlast = 1'b0;
    int_tuser = 1'b0;

    case (state_reg)
        STATE_IDLE: begin
            s_ip_hdr_ready_next = ~m_udp_hdr_valid_next;
            if (s_ip_hdr_ready && s_ip_hdr_valid) begin
                s_ip_hdr_ready_next = 1'b0;
                s_ip_payload_axis_tready_next = 1'b1;
                store_ip_hdr = 1'b1;
                state_next = STATE_READ_HEADER;
            end else begin
                state_next = STATE_IDLE;
            end
        end
        STATE_READ_HEADER: begin
            s_ip_payload_axis_tready_next = 1'b1;
            word_count_next = {s_ip_payload_axis_tdata[39:32], s_ip_payload_axis_tdata[47:40]} - 16'd8;
            if (in_xfer) begin
                store_udp_hdr = 1'b1;
                if (!s_ip_payload_axis_tlast) begin
                    m_udp_hdr_valid_next = 1'b1;
                    s_ip_payload_axis_tready_next = int_tready_early;
                    state_next = STATE_READ_PAYLOAD;
                end else begin
                    error_header_early_termination_next = 1'b1;
                    m_udp_hdr_valid_next = 1'b0;
                    s_ip_hdr_ready_next = 1'b1;
                    s_ip_payload_axis_tready_next = 1'b0;
                    state_next = STATE_IDLE;
                end
            end else begin
                state_next = STATE_READ_HEADER;
            end
        end
        STATE_READ_PAYLOAD: begin
            s_ip_payload_axis_tready_next = int_tready_early;
            int_tdata = s_ip_payload_axis_tdata;
            int_tkeep = s_ip_payload_axis_tkeep;
            int_tlast = s_ip_payload_axis_tlast;
            int_tuser = s_ip_payload_axis_tuser;
            if (in_xfer) begin
                word_count_next = word_count_reg - 16'd8;
                int_tvalid = 1'b1;
                if (word_count_reg <= 16'd8) begin
                    int_tkeep = s_ip_payload_axis_tkeep & ~(8'hff << word_count_reg[3:0]);
                    if (s_ip_payload_axis_tlast) begin
                        if ({1'b0, ones_cnt} < word_count_reg[4:0]) begin
                            error_payload_early_termination_next = 1'b1;
                            int_tuser = 1'b1;
                        end
                        s_ip_payload_axis_tready_next = 1'b0;
                        s_ip_hdr_ready_next = ~m_udp_hdr_valid_next;
                        state_next = STATE_IDLE;
                    end else begin
                        int_tvalid = 1'b0;
                        state_next = STATE_READ_PAYLOAD_LAST;
                    end
                end else begin
                    if (s_ip_payload_axis_tlast) begin
                        error_payload_early_termination_next = 1'b1;
                        int_tuser = 1'b1;
                        s_ip_payload_axis_tready_next = 1'b0;
                        s_ip_hdr_ready_next = ~m_udp_hdr_valid_next;
                        state_next = STATE_IDLE;
                    end else begin
                        state_next = STATE_READ_PAYLOAD;
                    end
                end
            end else begin
                state_next = STATE_READ_PAYLOAD;
            end
        end
        STATE_READ_PAYLOAD_LAST: begin
            s_ip_payload_axis_tready_next = int_tready_early;
            int_tdata = last_word_data_reg;
            int_tkeep = last_word_keep_reg;
            int_tlast = s_ip_payload_axis_tlast;
            int_tuser = s_ip_payload_axis_tuser;
            if (in_xfer && s_ip_payload_axis_tlast) begin
                s_ip_hdr_ready_next = ~m_udp_hdr_valid_next;
                s_ip_payload_axis_tready_next = 1'b0;
                int_tvalid = 1'b1;
                state_next = STATE_IDLE;
            end else begin
                state_next = STATE_READ_PAYLOAD_LAST;
            end
        end
        STATE_WAIT_LAST: begin
            s_ip_payload_axis_tready_next = 1'b1;
            if (in_xfer && s_ip_payload_axis_tlast) begin
                s_ip_hdr_ready_next = ~m_udp_hdr_valid_next;
                s_ip_payload_axis_tready_next = 1'b0;
                state_next = STATE_IDLE;
            end else begin
                state_next = STATE_WAIT_LAST;
            end
        end
        default: begin
            state_next = STATE_IDLE;
        end
    endcase
end

always @(posedge clk) begin
    if (rst) begin
        state_reg <= STATE_IDLE;
        s_ip_hdr_ready_reg <= 1'b0;
        s_ip_payload_axis_tready_reg <= 1'b0;
        m_udp_hdr_valid_reg <= 1'b0;
        busy_reg <= 1'b0;
        error_header_early_termination_reg <= 1'b0;
        error_payload_early_termination_reg <= 1'b0;
    end else begin
        state_reg <= state_next;
        s_ip_hdr_ready_reg <= s_ip_hdr_ready_next;
        s_ip_payload_axis_tready_reg <= s_ip_payload_axis_tready_next;
        m_udp_hdr_valid_reg <= m_udp_hdr_valid_next;
        error_header_early_termination_reg <= error_header_early_termination_next;
        error_payload_early_termination_reg <= error_payload_early_termination_next;
        busy_reg <= (state_next != STATE_IDLE);
    end

    word_count_reg <= word_count_next;

    if (state_reg == STATE_READ_PAYLOAD) begin
        last_word_data_reg <= int_tdata;
        last_word_keep_reg <= int_tkeep;
    end

    if (store_ip_hdr) begin
        m_eth_dest_mac_reg <= s_eth_dest_mac;
        m_eth_src_mac_reg <= s_eth_src_mac;
        m_eth_type_reg <= s_eth_type;
        m_ip_version_reg <= s_ip_version;
        m_ip_ihl_reg <= s_ip_ihl;
        m_ip_dscp_reg <= s_ip_dscp;
        m_ip_ecn_reg <= s_ip_ecn;
        m_ip_length_reg <= s_ip_length;
        m_ip_identification_reg <= s_ip_identification;
        m_ip_flags_reg <= s_ip_flags;
        m_ip_fragment_offset_reg <= s_ip_fragment_offset;
        m_ip_ttl_reg <= s_ip_ttl;
        m_ip_protocol_reg <= s_ip_protocol;
        m_ip_header_checksum_reg <= s_ip_header_checksum;
        m_ip_source_ip_reg <= s_ip_source_ip;
        m_ip_dest_ip_reg <= s_ip_dest_ip;
    end

    if (store_udp_hdr) begin
        m_udp_source_port_reg <= {s_ip_payload_axis_tdata[7:0], s_ip_payload_axis_tdata[15:8]};
        m_udp_dest_port_reg <= {s_ip_payload_axis_tdata[23:16], s_ip_payload_axis_tdata[31:24]};
        m_udp_length_reg <= {s_ip_payload_axis_tdata[39:32], s_ip_payload_axis_tdata[47:40]};
        m_udp_checksum_reg <= {s_ip_payload_axis_tdata[55:48], s_ip_payload_axis_tdata[63:56]};
    end
end

// output skid buffer
reg [63:0] out_tdata_reg = 64'd0;
reg [7:0]  out_tkeep_reg = 8'd0;
reg        out_tvalid_reg = 1'b0;
reg        out_tlast_reg = 1'b0;
reg        out_tuser_reg = 1'b0;
reg [63:0] tmp_tdata_reg = 64'd0;
reg [7:0]  tmp_tkeep_reg = 8'd0;
reg        tmp_tvalid_reg = 1'b0;
reg        tmp_tlast_reg = 1'b0;
reg        tmp_tuser_reg = 1'b0;
reg        int_tready_reg = 1'b0;

assign int_tready_early = m_udp_payload_axis_tready | (~tmp_tvalid_reg & ~out_tvalid_reg);

assign m_udp_payload_axis_tdata = out_tdata_reg;
assign m_udp_payload_axis_tkeep = out_tkeep_reg;
assign m_udp_payload_axis_tvalid = out_tvalid_reg;
assign m_udp_payload_axis_tlast = out_tlast_reg;
assign m_udp_payload_axis_tuser = out_tuser_reg;

always @(posedge clk) begin
    int_tready_reg <= int_tready_early;
    if (int_tready_reg) begin
        if (m_udp_payload_axis_tready || !out_tvalid_reg) begin
            out_tdata_reg <= int_tdata;
            out_tkeep_reg <= int_tkeep;
            out_tvalid_reg <= int_tvalid;
            out_tlast_reg <= int_tlast;
            out_tuser_reg <= int_tuser;
        end else begin
            tmp_tdata_reg <= int_tdata;
            tmp_tkeep_reg <= int_tkeep;
            tmp_tvalid_reg <= int_tvalid;
            tmp_tlast_reg <= int_tlast;
            tmp_tuser_reg <= int_tuser;
        end
    end else if (m_udp_payload_axis_tready) begin
        out_tdata_reg <= tmp_tdata_reg;
        out_tkeep_reg <= tmp_tkeep_reg;
        out_tvalid_reg <= tmp_tvalid_reg;
        out_tlast_reg <= tmp_tlast_reg;
        out_tuser_reg <= tmp_tuser_reg;
        tmp_tvalid_reg <= 1'b0;
    end
    if (rst) begin
        out_tvalid_reg <= 1'b0;
        tmp_tvalid_reg <= 1'b0;
        int_tready_reg <= 1'b0;
    end
end

endmodule
