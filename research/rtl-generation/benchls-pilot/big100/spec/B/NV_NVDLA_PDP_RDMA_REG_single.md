# NV_NVDLA_PDP_RDMA_REG_single (register file slice)
|port|dir|w|
|-|-|-|
|nvdla_core_clk|in|1|
|nvdla_core_rstn|in|1|
|reg_offset|in|12|
|reg_wr_data|in|32|
|reg_wr_en|in|1|
|consumer|in|1|
|status_0|in|2|
|status_1|in|2|
|producer|out|1|
|reg_rd_data|out|32|

## Register
producer: posedge nvdla_core_clk, async active-low nvdla_core_rstn, reset 0. If reg_wr_en & reg_offset==0x004: producer <= reg_wr_data[0]; else hold. (Writes to any other offset, incl. 0x000, change nothing.)

## Read mux (combinational, independent of reg_wr_en)
|reg_offset|reg_rd_data|
|-|-|
|0x004|bit16=consumer, bit0=producer, others 0|
|0x000|bits17:16=status_1, bits1:0=status_0, others 0|
|other|0|
Simulation-only $display/$finish code has no hardware effect.

```python
class M:
 def reset(s):s.p=0
 def rd(s,i):
  o=i['reg_offset']
  return i['consumer']<<16|s.p if o==4 else i['status_1']<<16|i['status_0'] if o==0 else 0
 def step(s,i):  # edge, then outputs (rd uses current inputs)
  if i['reg_wr_en'] and i['reg_offset']==4:s.p=i['reg_wr_data']&1
  return{'producer':s.p,'reg_rd_data':s.rd(i)}
```
