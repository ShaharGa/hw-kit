The module is named autovcoder_100787 and is purely combinational with no parameters. It is a RISC-V formal specification checker for the MULHSU instruction with 32-bit registers.

Inputs are rvfi_valid (1 bit) and the 32-bit values rvfi_insn, rvfi_pc_rdata, rvfi_rs1_rdata, rvfi_rs2_rdata and rvfi_mem_rdata (the last is unused). Outputs are spec_valid and spec_trap (1 bit each), spec_rs1_addr, spec_rs2_addr and spec_rd_addr (5 bits each), spec_rd_wdata, spec_pc_wdata, spec_mem_addr and spec_mem_wdata (32 bits each), and spec_mem_rmask and spec_mem_wmask (4 bits each).

spec_valid is high exactly when rvfi_valid is high, instruction bits 31 to 25 equal 0000001, bits 14 to 12 equal 010, and bits 6 to 0 equal 0110011. spec_rs1_addr is instruction bits 19 to 15, spec_rs2_addr is bits 24 to 20, and spec_rd_addr is bits 11 to 7; these are output regardless of validity.

spec_rd_wdata is zero when the rd field is zero. Otherwise it is the upper 32 bits of the 64-bit product of rvfi_rs1_rdata treated as a signed number and rvfi_rs2_rdata treated as an unsigned number: sign-extend rs1 to 64 bits, zero-extend rs2 to 64 bits, multiply keeping the low 64 bits of the result, and take bits 63 to 32. spec_pc_wdata is rvfi_pc_rdata plus 4, wrapping modulo 2 to the 32. spec_trap is always 0, and spec_mem_addr, spec_mem_rmask, spec_mem_wmask and spec_mem_wdata are always zero.
