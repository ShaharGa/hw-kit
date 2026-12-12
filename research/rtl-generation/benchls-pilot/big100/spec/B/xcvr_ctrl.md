# xcvr_ctrl (transceiver reconfiguration sequencer)
No parameters. Clock reconfig_clk rising edge; reconfig_rst synchronous, active high.

| port | dir | width | meaning |
|-|-|-|-|
| reconfig_clk | in | 1 | clock |
| reconfig_rst | in | 1 | sync reset, high |
| pll_locked_in | in | 1 | async PLL lock |
| xcvr_reconfig_address | out | 19 | = addr reg |
| xcvr_reconfig_read | out | 1 | = rd reg |
| xcvr_reconfig_write | out | 1 | = wr reg |
| xcvr_reconfig_readdata | in | 8 | read data |
| xcvr_reconfig_writedata | out | 8 | = wdata reg |
| xcvr_reconfig_waitrequest | in | 1 | wait |

Registers (all power-up 0): st(4), addr(19), rd, wr, wdata(8), rdata(8), rdv, dly(16), s1,s2,s3 (lock synchroniser: s1<=pll_locked_in, s2<=s1, s3<=s2; never reset).
reconfig_rst=1 forces st=0, rd=0, wr=0, rdv=0, dly=0 (addr, wdata, rdata, s1..s3 still take their normal next values).

Next-state logic (defaults: addr, wdata, rdata, rdv, dly hold; rd=wr=0; st=0). First matching row:
| case | action |
|-|-|
| rd or wr | waitrequest=1: keep rd, wr. Else rd=wr=0 and if rd: rdata<=readdata, rdv<=1. st holds |
| dly≠0 | dly<=dly−1; st holds |
| else | rdv<=0, then FSM table |

FSM table ("W a,d" = addr<=a, wdata<=d, wr<=1; "R a" = addr<=a, rd<=1):
| st | condition | action | next |
|-|-|-|-|
| 0 IDLE | s3 | dly<=0xFFFF | 1 |
| 0 | else | - | 0 |
| 1 | - | W 0x40143,0x80 | 2 |
| 2 | rdv & rdata[0] | W 0x200,0xD2 | 3 |
| 2 | else | R 0x40144 | 2 |
| 3 | - | W 0x201,0x02 | 4 |
| 4 | - | W 0x202,0x01 | 5 |
| 5 | - | W 0x203,0x96 | 6 |
| 6 | rdv & rdata==0x80 | W 0x200,0xF6 | 7 |
| 6 | else | R 0x207 | 6 |
| 7 | - | W 0x201,0x01 | 8 |
| 8 | - | W 0x202,0x03 | 9 |
| 9 | - | W 0x203,0x96 | 10 |
| 10 | rdv & rdata==0x80 | - | 11 |
| 10 | else | R 0x207 | 10 |
| 11 DONE | - | - | 11 |
| 12-15 | - | - | 0 |
rdv/rdata in conditions are pre-edge register values (rdv was not yet cleared). Finally, if s3=0: next st = 0 (overrides; other assignments kept).

```python
W={1:(0x40143,0x80,2),3:(0x201,2,4),4:(0x202,1,5),5:(0x203,0x96,6),7:(0x201,1,8),8:(0x202,3,9),9:(0x203,0x96,10)}
class M:
 def reset(s):s.st=s.a=s.rd=s.wr=s.wd=s.r=s.v=s.d=s.s1=s.s2=s.s3=0
 def step(s,rst,pll_locked_in,readdata,waitrequest):
  st,a,wd,r,v,d=s.st,s.a,s.wd,s.r,s.v,s.d;rd=wr=0;n=0
  if s.rd or s.wr:
   n=st
   if waitrequest:rd,wr=s.rd,s.wr
   elif s.rd:r,v=readdata,1
  elif d:d-=1;n=st
  else:
   ok=s.v
   v=0
   if st==0:
    if s.s3:d,n=0xFFFF,1
   elif st in W:a,wd,n=W[st];wr=1
   elif st==2:
    if ok and s.r&1:a,wd,wr,n=0x200,0xD2,1,3
    else:a,rd,n=0x40144,1,2
   elif st in(6,10):
    if ok and s.r==0x80:
     n=st+1
     if st==6:a,wd,wr=0x200,0xF6,1
    else:a,rd,n=0x207,1,st
   elif st==11:n=11
  if not s.s3:n=0
  s.s3,s.s2,s.s1=s.s2,s.s1,pll_locked_in
  s.st,s.a,s.rd,s.wr,s.wd,s.r,s.v,s.d=n,a,rd,wr,wd,r,v,d
  if rst:s.st=s.rd=s.wr=s.v=s.d=0
  return s.a,s.rd,s.wr,s.wd
```
