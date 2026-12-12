module xcvr_ctrl (
    input  wire        reconfig_clk,
    input  wire        reconfig_rst,
    input  wire        pll_locked_in,
    output wire [18:0] xcvr_reconfig_address,
    output wire        xcvr_reconfig_read,
    output wire        xcvr_reconfig_write,
    input  wire [7:0]  xcvr_reconfig_readdata,
    output wire [7:0]  xcvr_reconfig_writedata,
    input  wire        xcvr_reconfig_waitrequest
);

reg [3:0] st, st_n;
reg [18:0] addr, addr_n;
reg rd, rd_n, wr, wr_n, rdv, rdv_n;
reg [7:0] wdata, wdata_n, rdata, rdata_n;
reg [15:0] dly, dly_n;
reg s1, s2, s3;

assign xcvr_reconfig_address = addr;
assign xcvr_reconfig_read = rd;
assign xcvr_reconfig_write = wr;
assign xcvr_reconfig_writedata = wdata;

always @* begin
    st_n = 4'd0; addr_n = addr; wdata_n = wdata; rdata_n = rdata; rdv_n = rdv; dly_n = dly;
    rd_n = 1'b0; wr_n = 1'b0;
    if (rd | wr) begin
        st_n = st;
        if (xcvr_reconfig_waitrequest) begin
            rd_n = rd; wr_n = wr;
        end else if (rd) begin
            rdata_n = xcvr_reconfig_readdata; rdv_n = 1'b1;
        end
    end else if (dly != 16'd0) begin
        dly_n = dly - 16'd1; st_n = st;
    end else begin
        rdv_n = 1'b0;
        case (st)
        4'd0: if (s3) begin dly_n = 16'hFFFF; st_n = 4'd1; end
        4'd1: begin addr_n = 19'h40143; wdata_n = 8'h80; wr_n = 1'b1; st_n = 4'd2; end
        4'd2: if (rdv & rdata[0]) begin addr_n = 19'h200; wdata_n = 8'hD2; wr_n = 1'b1; st_n = 4'd3; end
              else begin addr_n = 19'h40144; rd_n = 1'b1; st_n = 4'd2; end
        4'd3: begin addr_n = 19'h201; wdata_n = 8'h02; wr_n = 1'b1; st_n = 4'd4; end
        4'd4: begin addr_n = 19'h202; wdata_n = 8'h01; wr_n = 1'b1; st_n = 4'd5; end
        4'd5: begin addr_n = 19'h203; wdata_n = 8'h96; wr_n = 1'b1; st_n = 4'd6; end
        4'd6: if (rdv && rdata == 8'h80) begin addr_n = 19'h200; wdata_n = 8'hF6; wr_n = 1'b1; st_n = 4'd7; end
              else begin addr_n = 19'h207; rd_n = 1'b1; st_n = 4'd6; end
        4'd7: begin addr_n = 19'h201; wdata_n = 8'h01; wr_n = 1'b1; st_n = 4'd8; end
        4'd8: begin addr_n = 19'h202; wdata_n = 8'h03; wr_n = 1'b1; st_n = 4'd9; end
        4'd9: begin addr_n = 19'h203; wdata_n = 8'h96; wr_n = 1'b1; st_n = 4'd10; end
        4'd10: if (rdv && rdata == 8'h80) st_n = 4'd11;
               else begin addr_n = 19'h207; rd_n = 1'b1; st_n = 4'd10; end
        4'd11: st_n = 4'd11;
        default: st_n = 4'd0;
        endcase
    end
    if (!s3) st_n = 4'd0;
end

always @(posedge reconfig_clk) begin
    s1 <= pll_locked_in; s2 <= s1; s3 <= s2;
    addr <= addr_n; wdata <= wdata_n; rdata <= rdata_n;
    if (reconfig_rst) begin
        st <= 4'd0; rd <= 1'b0; wr <= 1'b0; rdv <= 1'b0; dly <= 16'd0;
    end else begin
        st <= st_n; rd <= rd_n; wr <= wr_n; rdv <= rdv_n; dly <= dly_n;
    end
end

endmodule
