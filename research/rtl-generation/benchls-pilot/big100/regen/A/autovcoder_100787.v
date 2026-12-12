module autovcoder_100787 (
  input rvfi_valid, input [31:0] rvfi_insn, input [31:0] rvfi_pc_rdata, input [31:0] rvfi_rs1_rdata,
  input [31:0] rvfi_rs2_rdata, input [31:0] rvfi_mem_rdata,
  output spec_valid, output spec_trap, output [4:0] spec_rs1_addr, output [4:0] spec_rs2_addr,
  output [4:0] spec_rd_addr, output [31:0] spec_rd_wdata, output [31:0] spec_pc_wdata,
  output [31:0] spec_mem_addr, output [3:0] spec_mem_rmask, output [3:0] spec_mem_wmask,
  output [31:0] spec_mem_wdata
);
  wire [63:0] a = {{32{rvfi_rs1_rdata[31]}}, rvfi_rs1_rdata};
  wire [63:0] b = {32'd0, rvfi_rs2_rdata};
  wire [63:0] prod = a * b;
  assign spec_valid = rvfi_valid && rvfi_insn[31:25] == 7'b0000001 && rvfi_insn[14:12] == 3'b010 && rvfi_insn[6:0] == 7'b0110011;
  assign spec_rs1_addr = rvfi_insn[19:15];
  assign spec_rs2_addr = rvfi_insn[24:20];
  assign spec_rd_addr = rvfi_insn[11:7];
  assign spec_rd_wdata = (spec_rd_addr != 5'd0) ? prod[63:32] : 32'd0;
  assign spec_pc_wdata = rvfi_pc_rdata + 32'd4;
  assign spec_trap = 1'b0;
  assign spec_mem_addr = 32'd0; assign spec_mem_rmask = 4'd0; assign spec_mem_wmask = 4'd0; assign spec_mem_wdata = 32'd0;
endmodule
