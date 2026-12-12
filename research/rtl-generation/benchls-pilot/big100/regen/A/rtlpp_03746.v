module rtlpp_03746 (
    input  wire        clk,
    input  wire        rst,
    input  wire        s_eth_hdr_valid,
    output reg         s_eth_hdr_ready = 1'b0,
    input  wire [47:0] s_eth_dest_mac,
    input  wire [47:0] s_eth_src_mac,
    input  wire [15:0] s_eth_type,
    input  wire [63:0] s_eth_payload_axis_tdata,
    input  wire [7:0]  s_eth_payload_axis_tkeep,
    input  wire        s_eth_payload_axis_tvalid,
    output reg         s_eth_payload_axis_tready = 1'b0,
    input  wire        s_eth_payload_axis_tlast,
    input  wire        s_eth_payload_axis_tuser,
    output reg         m_frame_valid = 1'b0,
    input  wire        m_frame_ready,
    output reg  [47:0] m_eth_dest_mac = 48'd0,
    output reg  [47:0] m_eth_src_mac = 48'd0,
    output reg  [15:0] m_eth_type = 16'd0,
    output reg  [15:0] m_arp_htype = 16'd0,
    output reg  [15:0] m_arp_ptype = 16'd0,
    output reg  [7:0]  m_arp_hlen = 8'd0,
    output reg  [7:0]  m_arp_plen = 8'd0,
    output reg  [15:0] m_arp_oper = 16'd0,
    output reg  [47:0] m_arp_sha = 48'd0,
    output reg  [31:0] m_arp_spa = 32'd0,
    output reg  [47:0] m_arp_tha = 48'd0,
    output reg  [31:0] m_arp_tpa = 32'd0,
    output reg         busy = 1'b0,
    output reg         error_header_early_termination = 1'b0,
    output reg         error_invalid_header = 1'b0
);
    localparam S_IDLE = 2'd0, S_READ = 2'd1, S_WAIT = 2'd2;
    reg [1:0] state = 2'd0, state_n;
    reg [7:0] ptr = 8'd0, ptr_n;
    reg hdr_rdy_n, pl_rdy_n, fv_n, err_et_n, err_ih_n;
    reg st_hdr, st_w0, st_w1, st_w2, st_w3;
    wire [63:0] d = s_eth_payload_axis_tdata;
    wire checks_ok = (m_arp_hlen == 8'd6) && (m_arp_plen == 8'd4);

    always @* begin
        state_n = S_IDLE;
        hdr_rdy_n = 1'b0; pl_rdy_n = 1'b0;
        st_hdr = 0; st_w0 = 0; st_w1 = 0; st_w2 = 0; st_w3 = 0;
        ptr_n = ptr;
        err_et_n = 0; err_ih_n = 0;
        fv_n = m_frame_valid & ~m_frame_ready;
        case (state)
            S_IDLE: begin
                ptr_n = 8'd0;
                hdr_rdy_n = ~fv_n;
                if (s_eth_hdr_ready & s_eth_hdr_valid) begin
                    hdr_rdy_n = 1'b0;
                    pl_rdy_n = 1'b1;
                    st_hdr = 1'b1;
                    state_n = S_READ;
                end else state_n = S_IDLE;
            end
            S_READ: begin
                pl_rdy_n = 1'b1;
                state_n = S_READ;
                if (s_eth_payload_axis_tvalid) begin
                    ptr_n = ptr + 8'd1;
                    case (ptr)
                        8'd0: st_w0 = 1'b1;
                        8'd1: st_w1 = 1'b1;
                        8'd2: st_w2 = 1'b1;
                        8'd3: begin st_w3 = 1'b1; state_n = S_WAIT; end
                        default: ;
                    endcase
                    if (s_eth_payload_axis_tlast) begin
                        if (ptr != 8'd3 || s_eth_payload_axis_tkeep[3:0] != 4'hF)
                            err_et_n = 1'b1;
                        else if (!checks_ok)
                            err_ih_n = 1'b1;
                        else
                            fv_n = ~s_eth_payload_axis_tuser;
                        hdr_rdy_n = ~fv_n;
                        pl_rdy_n = 1'b0;
                        state_n = S_IDLE;
                    end
                end
            end
            S_WAIT: begin
                pl_rdy_n = 1'b1;
                state_n = S_WAIT;
                if (s_eth_payload_axis_tvalid & s_eth_payload_axis_tlast) begin
                    if (!checks_ok) err_ih_n = 1'b1;
                    else fv_n = ~s_eth_payload_axis_tuser;
                    hdr_rdy_n = ~fv_n;
                    pl_rdy_n = 1'b0;
                    state_n = S_IDLE;
                end
            end
            default: state_n = S_IDLE;
        endcase
    end

    always @(posedge clk) begin
        if (rst) begin
            state <= S_IDLE;
            ptr <= 8'd0;
            s_eth_payload_axis_tready <= 1'b0;
            m_frame_valid <= 1'b0;
            busy <= 1'b0;
            error_header_early_termination <= 1'b0;
            error_invalid_header <= 1'b0;
        end else begin
            state <= state_n;
            s_eth_hdr_ready <= hdr_rdy_n;
            s_eth_payload_axis_tready <= pl_rdy_n;
            ptr <= ptr_n;
            m_frame_valid <= fv_n;
            error_header_early_termination <= err_et_n;
            error_invalid_header <= err_ih_n;
            busy <= (state_n != S_IDLE);
        end
        if (st_hdr) begin
            m_eth_dest_mac <= s_eth_dest_mac;
            m_eth_src_mac <= s_eth_src_mac;
            m_eth_type <= s_eth_type;
        end
        if (st_w0) begin
            m_arp_htype <= {d[7:0], d[15:8]};
            m_arp_ptype <= {d[23:16], d[31:24]};
            m_arp_hlen <= d[39:32];
            m_arp_plen <= d[47:40];
            m_arp_oper <= {d[55:48], d[63:56]};
        end
        if (st_w1) begin
            m_arp_sha <= {d[7:0], d[15:8], d[23:16], d[31:24], d[39:32], d[47:40]};
            m_arp_spa[31:16] <= {d[55:48], d[63:56]};
        end
        if (st_w2) begin
            m_arp_spa[15:0] <= {d[7:0], d[15:8]};
            m_arp_tha <= {d[23:16], d[31:24], d[39:32], d[47:40], d[55:48], d[63:56]};
        end
        if (st_w3) begin
            m_arp_tpa <= {d[7:0], d[15:8], d[23:16], d[31:24]};
        end
    end
endmodule
