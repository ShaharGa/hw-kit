# NV_NVDLA_PDP_RDMA_REG_single

The module NV_NVDLA_PDP_RDMA_REG_single is a small register-file block with one writable bit and two readable registers. It has no parameters. Inputs: reg_offset (12 bits), reg_wr_data (32 bits), reg_wr_en (1 bit), nvdla_core_clk (clock), nvdla_core_rstn (active-low asynchronous reset), consumer (1 bit), status_0 (2 bits) and status_1 (2 bits). Outputs: reg_rd_data (32 bits, combinational) and producer (1 bit, a register).

There are two register addresses, given as 12-bit offsets: the pointer register at offset 004 hexadecimal and the status register at offset 000 hexadecimal.

producer is cleared to 0 when nvdla_core_rstn is 0. On a rising edge of nvdla_core_clk, if reg_wr_en is 1 and reg_offset equals 004 hex, producer is loaded with reg_wr_data bit 0; otherwise it holds. Writes to any other offset, including the read-only status register, have no effect.

Read data is purely combinational from reg_offset and does not depend on reg_wr_en. When reg_offset is 004 hex, reg_rd_data has consumer in bit 16, producer in bit 0 and zeros elsewhere. When reg_offset is 000 hex, reg_rd_data has status_1 in bits 17..16, status_0 in bits 1..0 and zeros elsewhere. For every other offset reg_rd_data is all zeros. Simulation-only display and debug code in the source has no functional effect.
