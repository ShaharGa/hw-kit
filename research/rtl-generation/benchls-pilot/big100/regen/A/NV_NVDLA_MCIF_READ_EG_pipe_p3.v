module NV_NVDLA_MCIF_READ_EG_pipe_p3 (
  input  wire         nvdla_core_clk,
  input  wire         nvdla_core_rstn,
  input  wire [513:0] dma1_pd,
  input  wire         dma1_vld,
  input  wire         mcif2sdp_rd_rsp_ready,
  output reg          dma1_rdy,
  output wire [513:0] mcif2sdp_rd_rsp_pd,
  output wire         mcif2sdp_rd_rsp_valid
);
  reg skid_valid, skid_ready_flop;
  reg [513:0] skid_data;
  reg pipe_valid;
  reg [513:0] pipe_data;
  wire pipe_ready_bc = mcif2sdp_rd_rsp_ready | ~pipe_valid;
  wire catch = dma1_vld & skid_ready_flop & ~pipe_ready_bc;
  wire skid_ready = skid_valid ? pipe_ready_bc : ~catch;
  wire skid_out_valid = skid_ready_flop ? dma1_vld : skid_valid;
  wire [513:0] skid_out_data = skid_ready_flop ? dma1_pd : skid_data;
  always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
      skid_valid <= 1'b0;
      skid_ready_flop <= 1'b1;
      dma1_rdy <= 1'b1;
    end else begin
      skid_valid <= skid_valid ? ~pipe_ready_bc : catch;
      skid_ready_flop <= skid_ready;
      dma1_rdy <= skid_ready;
    end
  end
  always @(posedge nvdla_core_clk) begin
    if (catch) skid_data <= dma1_pd;
  end
  always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) pipe_valid <= 1'b0;
    else pipe_valid <= pipe_ready_bc ? skid_out_valid : 1'b1;
  end
  always @(posedge nvdla_core_clk) begin
    if (pipe_ready_bc && skid_out_valid) pipe_data <= skid_out_data;
  end
  assign mcif2sdp_rd_rsp_valid = pipe_valid;
  assign mcif2sdp_rd_rsp_pd = pipe_data;
endmodule
