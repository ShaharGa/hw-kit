# autovcoder_081494
Params (defaults used): DW=1, AW=0, NUM_WRITE=0, RST_VECTOR=1'b0.
|port|dir|w|
|-|-|-|
|CLK|in|1|
|RST|in|1|
|WE|in|2 ([-1:0])|
|WADDR|in|2 ([-1:0])|
|WDATA|in|2 ([-1:0])|
|DO|out|1|

One 1-bit register r = DO. posedge CLK, synchronous reset active LOW: if RST==0, r<=0; else r holds (NUM_WRITE=0 so no write port exists; WE/WADDR/WDATA are unused). Initial value before any reset undefined.
```python
class M:
 def reset(s):s.r=0
 def step(s,i):
  if not i['RST']:s.r=0
  return{'DO':s.r}
```
