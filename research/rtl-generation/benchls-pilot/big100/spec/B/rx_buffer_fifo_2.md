# rx_buffer_fifo_2 (WIDTH=400)
| port | dir | w | meaning |
|-|-|-|-|
| clk | in | 1 | posedge |
| arst | in | 1 | async high, all regs 0 |
| din | in | 400 | |
| din_valid,dout_wait | in | 1 | |
| dout | out | 400 | reg |
| dout_valid | out | 1 | cv & ~dout_wait |
| overflow | out | 1 | reg |
Regs (reset 0): sa,sb (400b), wp,rp (2b), cv, dout, overflow.
Comb: full=(wp[1]^rp[1])&(wp[0]==rp[0]); empty=(wp==rp); rn=(~empty&(~cv|~dout_wait)) | (din_valid&full).
| reg | posedge update (pre-edge values) |
|-|-|
| wp | din_valid: wp+1 mod 4 |
| sa/sb | din_valid: wp[0]==0 ? sa=din : sb=din |
| cv | rn ? 1 : cv&dout_wait |
| dout | rn: rp[0]==0 ? sa : sb |
| rp | rn: rp+1 mod 4 |
| overflow | din_valid&full&cv&dout_wait |
```python
class M:
 def reset(s):s.a=s.b=s.w=s.r=s.cv=s.d=s.ov=0
 def step(s,i):
  dv,dw=i['din_valid'],i['dout_wait']
  full=((s.w^s.r)==2);emp=s.w==s.r
  o=dict(dout=s.d,overflow=s.ov,dout_valid=s.cv&(1-dw))
  rn=(not emp and(not s.cv or not dw))or(dv and full)
  s.ov=int(dv and full and s.cv and dw)
  s.cv=1 if rn else s.cv&dw
  if rn:s.d=s.b if s.r&1 else s.a;s.r=(s.r+1)&3
  if dv:
   if s.w&1:s.b=i['din']
   else:s.a=i['din']
   s.w=(s.w+1)&3
  return o # pre-edge outputs
```
