# autovcoder_094389 (combinational, RISC-V SRA checker)
|port|dir|width|meaning|
|-|-|-|-|
|rvfi_valid|in|1|valid|
|rvfi_insn|in|32|instruction|
|rvfi_pc_rdata|in|32|PC|
|rvfi_rs1_rdata|in|32|rs1 value|
|rvfi_rs2_rdata|in|32|rs2 value|
|rvfi_mem_rdata|in|32|unused|
|spec_valid|out|1|is SRA|
|spec_trap|out|1|const 0|
|spec_rs1_addr|out|5|insn[19:15]|
|spec_rs2_addr|out|5|insn[24:20]|
|spec_rd_addr|out|5|insn[11:7]|
|spec_rd_wdata|out|32|result|
|spec_pc_wdata|out|32|pc+4 mod 2^32|
|spec_mem_addr|out|32|const 0|
|spec_mem_rmask|out|4|const 0|
|spec_mem_wmask|out|4|const 0|
|spec_mem_wdata|out|32|const 0|
Decode:
|field|bits|required|
|-|-|-|
|funct7|31:25|0100000|
|funct3|14:12|101|
|opcode|6:0|0110011|
spec_valid = rvfi_valid AND all three match (rs fields/rd don't care).
spec_rd_wdata = 0 if rd==0 else rs1 (signed, 32b) arithmetic-shift-right by rs2[4:0].
```python
def f(valid, insn, pc, rs1, rs2, mem):
    rd = (insn >> 7) & 31
    v = valid and insn >> 25 == 0x20 and (insn >> 12) & 7 == 5 and insn & 127 == 0x33
    s = rs1 - (1 << 32) if rs1 >> 31 else rs1
    res = (s >> (rs2 & 31)) & 0xFFFFFFFF
    return dict(spec_valid=int(v), spec_trap=0,
        spec_rs1_addr=(insn >> 15) & 31, spec_rs2_addr=(insn >> 20) & 31,
        spec_rd_addr=rd, spec_rd_wdata=res if rd else 0,
        spec_pc_wdata=(pc + 4) & 0xFFFFFFFF, spec_mem_addr=0,
        spec_mem_rmask=0, spec_mem_wmask=0, spec_mem_wdata=0)
```
