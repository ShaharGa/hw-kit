module rtlpp_03536 (
    input  wire        aclk,
    input  wire        aresetn,
    input  wire [31:0] s_axi_awaddr,
    input  wire [2:0]  s_axi_awprot,
    input  wire        s_axi_awvalid,
    output reg         s_axi_awready,
    input  wire [31:0] s_axi_wdata,
    input  wire [3:0]  s_axi_wstrb,
    input  wire        s_axi_wvalid,
    output reg         s_axi_wready,
    output reg  [1:0]  s_axi_bresp,
    output reg         s_axi_bvalid,
    input  wire        s_axi_bready,
    input  wire [31:0] s_axi_araddr,
    input  wire [2:0]  s_axi_arprot,
    input  wire        s_axi_arvalid,
    output reg         s_axi_arready,
    output reg  [31:0] s_axi_rdata,
    output reg  [1:0]  s_axi_rresp,
    output reg         s_axi_rvalid,
    input  wire        s_axi_rready,
    output reg  [63:0] m_axi_awaddr,
    output reg  [5:0]  m_axi_awprot,
    output reg  [1:0]  m_axi_awvalid,
    input  wire [1:0]  m_axi_awready,
    output reg  [63:0] m_axi_wdata,
    output reg  [7:0]  m_axi_wstrb,
    output reg  [1:0]  m_axi_wvalid,
    input  wire [1:0]  m_axi_wready,
    input  wire [3:0]  m_axi_bresp,
    input  wire [1:0]  m_axi_bvalid,
    output reg  [1:0]  m_axi_bready,
    output reg  [63:0] m_axi_araddr,
    output reg  [5:0]  m_axi_arprot,
    output reg  [1:0]  m_axi_arvalid,
    input  wire [1:0]  m_axi_arready,
    input  wire [63:0] m_axi_rdata,
    input  wire [3:0]  m_axi_rresp,
    input  wire [1:0]  m_axi_rvalid,
    output reg  [1:0]  m_axi_rready
);

always @(posedge aclk) begin
    if (!aresetn) begin
        s_axi_awready <= 1'b0;
        s_axi_wready <= 1'b0;
        s_axi_bresp <= 2'b00;
        s_axi_bvalid <= 1'b0;
        s_axi_arready <= 1'b0;
        s_axi_rdata <= 32'd0;
        s_axi_rresp <= 2'b00;
        s_axi_rvalid <= 1'b0;
        m_axi_awaddr <= 64'd0;
        m_axi_awprot <= 6'd0;
        m_axi_awvalid <= 2'd0;
        m_axi_wdata <= 64'd0;
        m_axi_wstrb <= 8'd0;
        m_axi_wvalid <= 2'd0;
        m_axi_bready <= 2'd0;
        m_axi_araddr <= 64'd0;
        m_axi_arprot <= 6'd0;
        m_axi_arvalid <= 2'd0;
        m_axi_rready <= 2'd0;
    end else begin
        s_axi_awready <= s_axi_awvalid & ~s_axi_awready;
        s_axi_wready <= s_axi_wvalid & ~s_axi_wready;
        s_axi_arready <= s_axi_arvalid & ~s_axi_arready;

        if (s_axi_bready && s_axi_bvalid)
            s_axi_bvalid <= 1'b0;
        else if (s_axi_wready && s_axi_wvalid && s_axi_awready && s_axi_awvalid) begin
            s_axi_bvalid <= 1'b1;
            s_axi_bresp <= 2'b00;
        end

        if (s_axi_rready && s_axi_rvalid)
            s_axi_rvalid <= 1'b0;
        else if (s_axi_arready && s_axi_arvalid) begin
            s_axi_rvalid <= 1'b1;
            s_axi_rdata <= 32'hDEADBEEF;
            s_axi_rresp <= 2'b00;
        end

        m_axi_awvalid <= {s_axi_awvalid, s_axi_awvalid};
        m_axi_awaddr <= {s_axi_awaddr, s_axi_awaddr};
        m_axi_awprot <= {s_axi_awprot, s_axi_awprot};
        m_axi_wvalid <= {s_axi_wvalid, s_axi_wvalid};
        m_axi_wdata <= {s_axi_wdata, s_axi_wdata};
        m_axi_wstrb <= {s_axi_wstrb, s_axi_wstrb};
        m_axi_bready <= {s_axi_bready, s_axi_bready};
        m_axi_arvalid <= {s_axi_arvalid, s_axi_arvalid};
        m_axi_araddr <= {s_axi_araddr, s_axi_araddr};
        m_axi_arprot <= {s_axi_arprot, s_axi_arprot};
        m_axi_rready <= {s_axi_rready, s_axi_rready};
    end
end

endmodule
