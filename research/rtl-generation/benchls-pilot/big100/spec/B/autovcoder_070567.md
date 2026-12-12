# autovcoder_070567 — single-port RAM
Parameters (defaults used): ADDR_WIDTH=8, DATA_WIDTH=8, MEM_SIZE=256, RAM_TYPE="block", DOUT_REGS=0, MODE="WRITE_FIRST", FILLMEM=0, FILLMEM_DATA=0, READMEMB=0, READMEMH=0, READMEM_FILE="".
| port | dir | width | meaning |
|---|---|---|---|
| clk | in | 1 | posedge clock |
| en | in | 1 | port enable |
| regcke | in | 1 | output reg enable (unused when DOUT_REGS=0) |
| we | in | 1 | write enable |
| addr | in | 8 | address |
| din | in | 8 | write data |
| dout | out | 8 | read data = tmp |
State: mem[256] x 8 bit, tmp 8 bit; no reset, no init (FILLMEM=0).
Per posedge (WRITE_FIRST):
| en | we | mem[addr] | tmp |
|---|---|---|---|
| 0 | x | hold | hold |
| 1 | 1 | din | din |
| 1 | 0 | hold | mem[addr] |
dout = tmp (no output register). (READ_FIRST would set tmp=old mem[addr]; DOUT_REGS=1 would add reg_dout<=tmp when regcke — not used.)
```python
class M:
    def reset(self): self.mem = [0]*256; self.tmp = 0  # power-up unknown
    def step(self, i):
        if i['en']:
            a = i['addr']
            if i['we']: self.mem[a] = i['din']; self.tmp = i['din']
            else: self.tmp = self.mem[a]
        return {'dout': self.tmp}
```
