module rtlpp_01320 (
  input aclk, input aresetn,
  input [11:0] s_axi_awid, input [31:0] s_axi_awaddr, input [3:0] s_axi_awlen,
  input [2:0] s_axi_awsize, input [1:0] s_axi_awburst, input [1:0] s_axi_awlock,
  input [3:0] s_axi_awcache, input [2:0] s_axi_awprot, input [3:0] s_axi_awqos,
  input s_axi_awvalid, output reg s_axi_awready,
  input [11:0] s_axi_wid, input [31:0] s_axi_wdata, input [3:0] s_axi_wstrb,
  input s_axi_wlast, input s_axi_wvalid, output reg s_axi_wready,
  output reg [11:0] s_axi_bid, output reg [1:0] s_axi_bresp, output reg s_axi_bvalid,
  input s_axi_bready,
  input [11:0] s_axi_arid, input [31:0] s_axi_araddr, input [3:0] s_axi_arlen,
  input [2:0] s_axi_arsize, input [1:0] s_axi_arburst, input [1:0] s_axi_arlock,
  input [3:0] s_axi_arcache, input [2:0] s_axi_arprot, input [3:0] s_axi_arqos,
  input s_axi_arvalid, output reg s_axi_arready,
  output reg [11:0] s_axi_rid, output reg [31:0] s_axi_rdata, output reg [1:0] s_axi_rresp,
  output reg s_axi_rlast, output reg s_axi_rvalid, input s_axi_rready,
  output [11:0] m_axi_awid, output [31:0] m_axi_awaddr, output [7:0] m_axi_awlen,
  output [2:0] m_axi_awsize, output [1:0] m_axi_awburst, output m_axi_awlock,
  output [3:0] m_axi_awcache, output [2:0] m_axi_awprot, output [3:0] m_axi_awregion,
  output [3:0] m_axi_awqos, output m_axi_awvalid, input m_axi_awready,
  output [31:0] m_axi_wdata, output [3:0] m_axi_wstrb, output m_axi_wlast,
  output m_axi_wvalid, input m_axi_wready,
  input [11:0] m_axi_bid, input [1:0] m_axi_bresp, input m_axi_bvalid, output m_axi_bready,
  output [11:0] m_axi_arid, output [31:0] m_axi_araddr, output [7:0] m_axi_arlen,
  output [2:0] m_axi_arsize, output [1:0] m_axi_arburst, output m_axi_arlock,
  output [3:0] m_axi_arcache, output [2:0] m_axi_arprot, output [3:0] m_axi_arregion,
  output [3:0] m_axi_arqos, output m_axi_arvalid, input m_axi_arready,
  input [11:0] m_axi_rid, input [31:0] m_axi_rdata, input [1:0] m_axi_rresp,
  input m_axi_rlast, input m_axi_rvalid, output m_axi_rready
);
  assign m_axi_awid = s_axi_awid; assign m_axi_awaddr = s_axi_awaddr;
  assign m_axi_awlen = {4'b0, s_axi_awlen}; assign m_axi_awsize = s_axi_awsize;
  assign m_axi_awburst = s_axi_awburst; assign m_axi_awlock = s_axi_awlock[0];
  assign m_axi_awcache = s_axi_awcache; assign m_axi_awprot = s_axi_awprot;
  assign m_axi_awregion = 4'd0; assign m_axi_awqos = s_axi_awqos;
  assign m_axi_awvalid = s_axi_awvalid;
  assign m_axi_wdata = s_axi_wdata; assign m_axi_wstrb = s_axi_wstrb;
  assign m_axi_wlast = s_axi_wlast; assign m_axi_wvalid = s_axi_wvalid;
  assign m_axi_bready = s_axi_bready;
  assign m_axi_arid = s_axi_arid; assign m_axi_araddr = s_axi_araddr;
  assign m_axi_arlen = {4'b0, s_axi_arlen}; assign m_axi_arsize = s_axi_arsize;
  assign m_axi_arburst = s_axi_arburst; assign m_axi_arlock = s_axi_arlock[0];
  assign m_axi_arcache = s_axi_arcache; assign m_axi_arprot = s_axi_arprot;
  assign m_axi_arregion = 4'd0; assign m_axi_arqos = s_axi_arqos;
  assign m_axi_arvalid = s_axi_arvalid;
  assign m_axi_rready = s_axi_rready;
  always @(posedge aclk or negedge aresetn) begin
    if (!aresetn) begin
      s_axi_awready <= 1'b0; s_axi_wready <= 1'b0; s_axi_arready <= 1'b0;
      s_axi_bvalid <= 1'b0; s_axi_bid <= 12'd0; s_axi_bresp <= 2'd0;
      s_axi_rvalid <= 1'b0; s_axi_rid <= 12'd0; s_axi_rdata <= 32'd0;
      s_axi_rresp <= 2'd0; s_axi_rlast <= 1'b0;
    end else begin
      s_axi_awready <= s_axi_awvalid & ~s_axi_awready;
      s_axi_wready <= s_axi_wvalid & ~s_axi_wready;
      s_axi_arready <= s_axi_arvalid & ~s_axi_arready;
      if (s_axi_bready & ~s_axi_bvalid) begin
        s_axi_bvalid <= 1'b1; s_axi_bid <= s_axi_awid; s_axi_bresp <= 2'd0;
      end else if (s_axi_bready & s_axi_bvalid) s_axi_bvalid <= 1'b0;
      if (s_axi_arvalid & s_axi_arready) begin
        s_axi_rvalid <= 1'b1; s_axi_rid <= s_axi_arid; s_axi_rdata <= 32'hDEADBEEF;
        s_axi_rresp <= 2'd0; s_axi_rlast <= 1'b1;
      end else if (s_axi_rready & s_axi_rvalid) begin
        s_axi_rvalid <= 1'b0; s_axi_rlast <= 1'b0;
      end
    end
  end
endmodule
