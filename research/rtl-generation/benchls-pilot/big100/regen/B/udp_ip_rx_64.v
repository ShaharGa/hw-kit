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
    output reg  [47:0] m_eth_dest_mac,
    output reg  [47:0] m_eth_src_mac,
    output reg  [15:0] m_eth_type,
    output reg  [3:0]  m_ip_version,
    output reg  [3:0]  m_ip_ihl,
    output reg  [5:0]  m_ip_dscp,
    output reg  [1:0]  m_ip_ecn,
    output reg  [15:0] m_ip_length,
    output reg  [15:0] m_ip_identification,
    output reg  [2:0]  m_ip_flags,
    output reg  [12:0] m_ip_fragment_offset,
    output reg  [7:0]  m_ip_ttl,
    output reg  [7:0]  m_ip_protocol,
    output reg  [15:0] m_ip_header_checksum,
    output reg  [31:0] m_ip_source_ip,
    output reg  [31:0] m_ip_dest_ip,
    output reg  [15:0] m_udp_source_port,
    output reg  [15:0] m_udp_dest_port,
    output reg  [15:0] m_udp_length,
    output reg  [15:0] m_udp_checksum,
    output reg  [63:0] m_udp_payload_axis_tdata,
    output reg  [7:0]  m_udp_payload_axis_tkeep,
    output wire        m_udp_payload_axis_tvalid,
    input  wire        m_udp_payload_axis_tready,
    output reg         m_udp_payload_axis_tlast,
    output reg         m_udp_payload_axis_tuser,
    output wire        busy,
    output wire        error_header_early_termination,
    output wire        error_payload_early_termination
);

reg [2:0] st, ns;
reg hr, pr, hv, busy_r, ehe, epe;
reg hr_n, pr_n, hv_n, ehe_n, epe_n;
reg [15:0] wc, wc_n;
reg [63:0] lwd;
reg [7:0] lwk;
reg ov, tv, ir;
reg [63:0] tdr; reg [7:0] tkr; reg tlr, tur;
reg store_hdr, store_w0, store_last;
reg [63:0] td_i; reg [7:0] tk_i; reg tv_i, tl_i, tu_i;
reg [3:0] tcK;
reg ov_n, tv_n;
integer k;

wire [63:0] D = s_ip_payload_axis_tdata;
wire [7:0]  K = s_ip_payload_axis_tkeep;
wire LAST = s_ip_payload_axis_tlast;
wire USER = s_ip_payload_axis_tuser;
wire MR = m_udp_payload_axis_tready;
wire hs = pr & s_ip_payload_axis_tvalid;
wire early = MR | (~tv & ~ov);

assign s_ip_hdr_ready = hr;
assign s_ip_payload_axis_tready = pr;
assign m_udp_hdr_valid = hv;
assign m_udp_payload_axis_tvalid = ov;
assign busy = busy_r;
assign error_header_early_termination = ehe;
assign error_payload_early_termination = epe;

always @* begin
    tcK = 4'd8;
    for (k = 7; k >= 0; k = k - 1)
        if (!K[k]) tcK = k;
end

always @* begin
    ns = 3'd0; hr_n = 1'b0; pr_n = 1'b0;
    store_hdr = 1'b0; store_w0 = 1'b0; store_last = 1'b0;
    wc_n = wc;
    hv_n = hv & ~m_udp_hdr_ready;
    ehe_n = 1'b0; epe_n = 1'b0;
    td_i = 64'd0; tk_i = 8'd0; tv_i = 1'b0; tl_i = 1'b0; tu_i = 1'b0;
    case (st)
    3'd0: begin
        hr_n = ~hv_n;
        if (hr & s_ip_hdr_valid) begin
            hr_n = 1'b0; pr_n = 1'b1; store_hdr = 1'b1; ns = 3'd1;
        end
    end
    3'd1: begin
        pr_n = 1'b1; ns = 3'd1;
        wc_n = {D[39:32], D[47:40]} - 16'd8;
        if (hs) begin
            store_w0 = 1'b1; hv_n = 1'b1; pr_n = early; ns = 3'd2;
            if (LAST) begin
                ehe_n = 1'b1; hv_n = 1'b0; hr_n = 1'b1; pr_n = 1'b0; ns = 3'd0;
            end
        end
    end
    3'd2: begin
        pr_n = early; td_i = D; tk_i = K; tl_i = LAST; tu_i = USER; store_last = 1'b1; ns = 3'd2;
        if (hs) begin
            wc_n = wc - 16'd8; tv_i = 1'b1;
            if (wc <= 16'd8) begin
                tk_i = K & ~(8'hFF << wc[3:0]);
                if (wc[3]) tk_i = K;
                if (LAST) begin
                    if ({1'b0, tcK} < wc[4:0]) begin epe_n = 1'b1; tu_i = 1'b1; end
                    pr_n = 1'b0; hr_n = ~hv_n; ns = 3'd0;
                end else begin
                    tv_i = 1'b0; ns = 3'd3;
                end
            end else if (LAST) begin
                epe_n = 1'b1; tu_i = 1'b1;
                pr_n = 1'b0; hr_n = ~hv_n; ns = 3'd0;
            end
        end
    end
    3'd3: begin
        pr_n = early; td_i = lwd; tk_i = lwk; tl_i = LAST; tu_i = USER; ns = 3'd3;
        if (hs & LAST) begin
            tv_i = 1'b1; pr_n = 1'b0; hr_n = ~hv_n; ns = 3'd0;
        end
    end
    3'd4: begin
        pr_n = 1'b1; ns = 3'd4;
        if (hs & LAST) begin
            pr_n = 1'b0; hr_n = ~hv_n; ns = 3'd0;
        end
    end
    default: ;
    endcase
end

always @* begin
    ov_n = ov; tv_n = tv;
    if (ir) begin
        if (MR | ~ov) ov_n = tv_i;
        else tv_n = tv_i;
    end else if (MR) begin
        ov_n = tv; tv_n = 1'b0;
    end
end

always @(posedge clk) begin
    wc <= wc_n;
    if (store_hdr) begin
        m_eth_dest_mac <= s_eth_dest_mac;
        m_eth_src_mac <= s_eth_src_mac;
        m_eth_type <= s_eth_type;
        m_ip_version <= s_ip_version;
        m_ip_ihl <= s_ip_ihl;
        m_ip_dscp <= s_ip_dscp;
        m_ip_ecn <= s_ip_ecn;
        m_ip_length <= s_ip_length;
        m_ip_identification <= s_ip_identification;
        m_ip_flags <= s_ip_flags;
        m_ip_fragment_offset <= s_ip_fragment_offset;
        m_ip_ttl <= s_ip_ttl;
        m_ip_protocol <= s_ip_protocol;
        m_ip_header_checksum <= s_ip_header_checksum;
        m_ip_source_ip <= s_ip_source_ip;
        m_ip_dest_ip <= s_ip_dest_ip;
    end
    if (store_w0) begin
        m_udp_source_port <= {D[7:0], D[15:8]};
        m_udp_dest_port <= {D[23:16], D[31:24]};
        m_udp_length <= {D[39:32], D[47:40]};
        m_udp_checksum <= {D[55:48], D[63:56]};
    end
    if (store_last) begin
        lwd <= td_i; lwk <= tk_i;
    end
    if (ir) begin
        if (MR | ~ov) begin
            m_udp_payload_axis_tdata <= td_i;
            m_udp_payload_axis_tkeep <= tk_i;
            m_udp_payload_axis_tlast <= tl_i;
            m_udp_payload_axis_tuser <= tu_i;
        end else begin
            tdr <= td_i; tkr <= tk_i; tlr <= tl_i; tur <= tu_i;
        end
    end else if (MR) begin
        m_udp_payload_axis_tdata <= tdr;
        m_udp_payload_axis_tkeep <= tkr;
        m_udp_payload_axis_tlast <= tlr;
        m_udp_payload_axis_tuser <= tur;
    end
    if (rst) begin
        st <= 3'd0; hr <= 1'b0; pr <= 1'b0; hv <= 1'b0; busy_r <= 1'b0;
        ehe <= 1'b0; epe <= 1'b0; ov <= 1'b0; ir <= 1'b0; tv <= 1'b0;
    end else begin
        st <= ns; hr <= hr_n; pr <= pr_n; hv <= hv_n; ehe <= ehe_n; epe <= epe_n;
        busy_r <= (ns != 3'd0);
        ov <= ov_n; ir <= early; tv <= tv_n;
    end
end

endmodule
