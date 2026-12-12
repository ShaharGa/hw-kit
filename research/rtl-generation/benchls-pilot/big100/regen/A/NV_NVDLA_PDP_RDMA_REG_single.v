module NV_NVDLA_PDP_RDMA_REG_single(reg_rd_data, reg_offset, reg_wr_data, reg_wr_en, nvdla_core_clk, nvdla_core_rstn, producer, consumer, status_0, status_1);
output reg [31:0] reg_rd_data;
input [11:0] reg_offset;
input [31:0] reg_wr_data;
input reg_wr_en;
input nvdla_core_clk;
input nvdla_core_rstn;
output reg producer;
input consumer;
input [1:0] status_0;
input [1:0] status_1;
always @(*) begin
  case (reg_offset)
    12'h004: reg_rd_data = {15'd0, consumer, 15'd0, producer};
    12'h000: reg_rd_data = {14'd0, status_1, 14'd0, status_0};
    default: reg_rd_data = 32'd0;
  endcase
end
always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
  if (!nvdla_core_rstn) producer <= 1'b0;
  else if (reg_wr_en && reg_offset == 12'h004) producer <= reg_wr_data[0];
end
endmodule
