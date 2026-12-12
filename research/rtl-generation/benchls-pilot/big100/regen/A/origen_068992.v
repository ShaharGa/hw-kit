module origen_068992(clock, reset, me_reg_write, me_mem_to_reg, me_mem_read_data, me_alu_result, me_rt_rd,
  wb_reg_write, wb_mem_to_reg, wb_data_memory, wb_alu_result, wb_rt_rd);
input clock, reset, me_reg_write, me_mem_to_reg;
input [31:0] me_mem_read_data;
input [31:0] me_alu_result;
input [4:0] me_rt_rd;
output reg wb_reg_write, wb_mem_to_reg;
output reg [31:0] wb_data_memory;
output reg [31:0] wb_alu_result;
output reg [4:0] wb_rt_rd;
always @(posedge clock or posedge reset) begin
  if (reset) begin
    wb_reg_write <= 1'b0; wb_mem_to_reg <= 1'b0; wb_data_memory <= 32'd0; wb_alu_result <= 32'd0; wb_rt_rd <= 5'd0;
  end else begin
    wb_reg_write <= me_reg_write; wb_mem_to_reg <= me_mem_to_reg; wb_data_memory <= me_mem_read_data;
    wb_alu_result <= me_alu_result; wb_rt_rd <= me_rt_rd;
  end
end
endmodule
