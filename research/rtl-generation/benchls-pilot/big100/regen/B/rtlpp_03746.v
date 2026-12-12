module rtlpp_03746 (
    input  wire        clk,
    input  wire        rst,
    input  wire        s_eth_hdr_valid,
    output wire        s_eth_hdr_ready,
    input  wire [47:0] s_eth_dest_mac,
    input  wire [47:0] s_eth_src_mac,
    input  wire [15:0] s_eth_type,
    input  wire [63:0] s_eth_payload_axis_tdata,
    input  wire [7:0]  s_eth_payload_axis_tkeep,
    input  wire        s_eth_payload_axis_tvalid,
    output wire        s_eth_payload_axis_tready,
    input  wire        s_eth_payload_axis_tlast,
    input  wire        s_eth_payload_axis_tuser,
    output wire        m_frame_valid,
    input  wire        m_frame_ready,
    output reg  [47:0] m_eth_dest_mac,
    output reg  [47:0] m_eth_src_mac,
    output reg  [15:0] m_eth_type,
    output reg  [15:0] m_arp_htype,
    output reg  [15:0] m_arp_ptype,
    output reg  [7:0]  m_arp_hlen,
    output reg  [7:0]  m_arp_plen,
    output reg  [15:0] m_arp_oper,
    output reg  [47:0] m_arp_sha,
    output reg  [31:0] m_arp_spa,
    output reg  [47:0] m_arp_tha,
    output reg  [31:0] m_arp_tpa,
    output reg         busy,
    output reg         error_header_early_termination,
    output reg         error_invalid_header
);
    reg [2:0] st;
    reg [7:0] ptr;
    reg hr, tr, fv;
    initial begin
        st = 0; ptr = 0; hr = 0; tr = 0; fv = 0; busy = 0;
        error_header_early_termination = 0; error_invalid_header = 0;
        m_eth_dest_mac = 0; m_eth_src_mac = 0; m_eth_type = 0;
        m_arp_htype = 0; m_arp_ptype = 0; m_arp_hlen = 0; m_arp_plen = 0; m_arp_oper = 0;
        m_arp_sha = 0; m_arp_spa = 0; m_arp_tha = 0; m_arp_tpa = 0;
    end

    assign s_eth_hdr_ready = hr;
    assign s_eth_payload_axis_tready = tr;
    assign m_frame_valid = fv;

    wire [63:0] d = s_eth_payload_axis_tdata;
    wire v = s_eth_payload_axis_tvalid;
    wire l = s_eth_payload_axis_tlast;
    wire bad = (m_arp_hlen != 8'd6) | (m_arp_plen != 8'd4);

    reg [2:0] st_n;
    reg [7:0] ptr_n;
    reg hr_n, tr_n, fv_n, eet_n, eih_n, st_eth, st_w;

    always @(*) begin
        st_n = 3'd0; hr_n = 1'b0; tr_n = 1'b0; ptr_n = ptr;
        fv_n = fv & ~m_frame_ready; eet_n = 1'b0; eih_n = 1'b0;
        st_eth = 1'b0; st_w = 1'b0;
        case (st)
            3'd0: begin
                ptr_n = 8'd0;
                hr_n = ~fv_n;
                if (hr & s_eth_hdr_valid) begin
                    hr_n = 1'b0; tr_n = 1'b1; st_n = 3'd1; st_eth = 1'b1;
                end
            end
            3'd1, 3'd2: begin
                tr_n = 1'b1; st_n = st;
                if (v & (st == 3'd1)) begin
                    ptr_n = ptr + 8'd1; st_w = 1'b1;
                    if (ptr == 8'd3) st_n = 3'd2;
                end
                if (v & l) begin
                    if ((st == 3'd1) & ((ptr != 8'd3) | (s_eth_payload_axis_tkeep[3:0] != 4'hF))) eet_n = 1'b1;
                    else if (bad) eih_n = 1'b1;
                    else fv_n = ~s_eth_payload_axis_tuser;
                    hr_n = ~fv_n; tr_n = 1'b0; st_n = 3'd0;
                end
            end
            default: ;
        endcase
    end

    always @(posedge clk) begin
        if (st_eth) begin
            m_eth_dest_mac <= s_eth_dest_mac;
            m_eth_src_mac <= s_eth_src_mac;
            m_eth_type <= s_eth_type;
        end
        if (st_w) begin
            case (ptr)
                8'd0: begin
                    m_arp_htype <= {d[7:0], d[15:8]};
                    m_arp_ptype <= {d[23:16], d[31:24]};
                    m_arp_hlen <= d[39:32];
                    m_arp_plen <= d[47:40];
                    m_arp_oper <= {d[55:48], d[63:56]};
                end
                8'd1: begin
                    m_arp_sha <= {d[7:0], d[15:8], d[23:16], d[31:24], d[39:32], d[47:40]};
                    m_arp_spa[31:16] <= {d[55:48], d[63:56]};
                end
                8'd2: begin
                    m_arp_spa[15:0] <= {d[7:0], d[15:8]};
                    m_arp_tha <= {d[23:16], d[31:24], d[39:32], d[47:40], d[55:48], d[63:56]};
                end
                8'd3: m_arp_tpa <= {d[7:0], d[15:8], d[23:16], d[31:24]};
                default: ;
            endcase
        end
        hr <= hr_n;
        if (rst) begin
            st <= 3'd0; ptr <= 8'd0; tr <= 1'b0; fv <= 1'b0; busy <= 1'b0;
            error_header_early_termination <= 1'b0; error_invalid_header <= 1'b0;
        end else begin
            st <= st_n; ptr <= ptr_n; tr <= tr_n; fv <= fv_n; busy <= (st_n != 3'd0);
            error_header_early_termination <= eet_n; error_invalid_header <= eih_n;
        end
    end
endmodule
