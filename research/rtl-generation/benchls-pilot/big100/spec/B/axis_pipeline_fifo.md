# axis_pipeline_fifo
Parameters used: DATA_WIDTH=8, KEEP_ENABLE=0, KEEP_WIDTH=1, LAST_ENABLE=1, ID_ENABLE=0, ID_WIDTH=8, DEST_ENABLE=0, DEST_WIDTH=8, USER_ENABLE=1, USER_WIDTH=1, LENGTH=2 → FIFO_ADDR_WIDTH=4 (16 entries, 5-bit pointers).
| port | dir | w | meaning |
|-|-|-|-|
| clk | in | 1 | posedge |
| rst | in | 1 | sync, active high |
| s_axis_tdata | in | 8 | |
| s_axis_tkeep | in | 1 | ignored (KEEP disabled) |
| s_axis_tvalid | in | 1 | |
| s_axis_tready | out | 1 | = r0 |
| s_axis_tlast | in | 1 | |
| s_axis_tid, s_axis_tdest | in | 8 | ignored |
| s_axis_tuser | in | 1 | |
| m_axis_tdata | out | 8 | = od |
| m_axis_tkeep | out | 1 | constant 1 |
| m_axis_tvalid | out | 1 | = ov |
| m_axis_tready | in | 1 | |
| m_axis_tlast | out | 1 | = ol |
| m_axis_tid, m_axis_tdest | out | 8 | constant 0 |
| m_axis_tuser | out | 1 | = ou |
All registers power up 0 (initial values). Beat = (data 8, last 1, user 1).
Stage registers (2-deep pipeline, no flow control inside; every posedge):
| reg | update | rst=1 |
|-|-|-|
| v0, b0 | v0 = s_axis_tvalid & r0; b0 = input beat | v0=0 |
| v1, b1 | v1=v0; b1=b0 | v1=0 |
| r1 | ~hf | 0 |
| r0 | r1 | 0 |
Output FIFO: mem[16] of beats (no init), wp, rp 5 bits. full = (wp == rp^16); empty = (wp==rp).
| reg | update (pre-edge values; rst overrides last) |
|-|-|
| hf | ((wp-rp) mod 32) >= 8 (not affected by rst) |
| mem[wp[3:0]], wp | if ~full & v1: mem=b1, wp+=1 (mod 32); rst: wp=0 (mem write still happens) |
| ov | if ~empty & (~ov \| m_axis_tready): 1; else ov & ~m_axis_tready; rst: 0 |
| od,ol,ou, rp | if ~empty & (~ov \| m_axis_tready): beat=mem[rp[3:0]], rp+=1; rst: rp=0 (od/ol/ou still load) |
Note: data in flight in v0/v1 when FIFO full is dropped (cannot occur with hf-based throttling).
```python
class M:
 def reset(s):
  s.v=[0,0];s.b=[(0,0,0)]*2;s.r0=s.r1=0;s.mem=[(0,0,0)]*16;s.wp=s.rp=s.hf=0;s.ov=0;s.ob=(0,0,0)
 def step(s,i):
  o=dict(s_axis_tready=s.r0,m_axis_tvalid=s.ov,m_axis_tdata=s.ob[0],m_axis_tlast=s.ob[1],m_axis_tuser=s.ob[2],m_axis_tkeep=1,m_axis_tid=0,m_axis_tdest=0)
  mr=i['m_axis_tready'];full=s.wp==s.rp^16;emp=s.wp==s.rp
  nhf=int((s.wp-s.rp)%32>=8)
  if not full and s.v[1]:s.mem[s.wp&15]=s.b[1];s.wp=(s.wp+1)%32
  nov=s.ov and not mr
  if not emp and(not s.ov or mr):s.ob=s.mem[s.rp&15];nov=1;s.rp=(s.rp+1)%32
  s.ov=int(nov)
  s.v=[int(i['s_axis_tvalid'] and s.r0),s.v[0]]
  s.b=[(i['s_axis_tdata'],i['s_axis_tlast'],i['s_axis_tuser']),s.b[0]]
  s.r0,s.r1=s.r1,1-s.hf;s.hf=nhf
  if i['rst']:s.v=[0,0];s.r0=s.r1=0;s.wp=s.rp=s.ov=0
  return o
```
