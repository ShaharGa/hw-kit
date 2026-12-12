# autovcoder_100787 — RVFI MULHSU spec, XLEN=32, combinational
| port | dir | w |
|---|---|---|
| rvfi_valid | in | 1 |
| rvfi_insn,rvfi_pc_rdata,rvfi_rs1_rdata,rvfi_rs2_rdata,rvfi_mem_rdata(unused) | in | 32 |
| spec_valid,spec_trap | out | 1 |
| spec_rs1_addr,spec_rs2_addr,spec_rd_addr | out | 5 |
| spec_rd_wdata,spec_pc_wdata,spec_mem_addr,spec_mem_wdata | out | 32 |
| spec_mem_rmask,spec_mem_wmask | out | 4 |
| output | value |
|---|---|
| spec_valid | rvfi_valid & insn[31:25]==1 & insn[14:12]==2 & insn[6:0]==0x33 |
| spec_rs1/rs2/rd_addr | insn[19:15] / insn[24:20] / insn[11:7] |
| spec_rd_wdata | rd!=0 ? bits 63:32 of (sext64(rs1_rdata)*zext64(rs2_rdata) mod 2^64) : 0 |
| spec_pc_wdata | pc_rdata+4 mod 2^32 |
| trap, mem_addr, rmask, wmask, mem_wdata | 0 |
```python
def f(rvfi_valid,rvfi_insn,rvfi_pc_rdata,rvfi_rs1_rdata,rvfi_rs2_rdata,rvfi_mem_rdata=0):
  x=rvfi_insn; a=rvfi_rs1_rdata; a-=(a>>31)<<32; rd=x>>7&31
  r=(a*rvfi_rs2_rdata%2**64)>>32
  return dict(spec_valid=int(bool(rvfi_valid) and x>>25==1 and x>>12&7==2 and x&127==51),
    spec_trap=0,spec_rs1_addr=x>>15&31,spec_rs2_addr=x>>20&31,spec_rd_addr=rd,
    spec_rd_wdata=r if rd else 0,spec_pc_wdata=(rvfi_pc_rdata+4)%2**32,
    spec_mem_addr=0,spec_mem_rmask=0,spec_mem_wmask=0,spec_mem_wdata=0)
```
