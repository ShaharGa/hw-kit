# vga_fifo
Parameters: aw=3, dw=8. Macros VGA_FIFO_ALL_ENTRIES and RW_CHECK undefined (so fw=wreq, fr=rreq, no full/empty gating).
| port | dir | w | meaning |
|-|-|-|-|
| clk | in | 1 | posedge |
| aclr | in | 1 | async reset, active LOW |
| sclr | in | 1 | sync reset, active high |
| wreq, rreq | in | 1 | write / read request |
| d | in | 8 | write data |
| q | out | 8 | mem[rp], combinational |
| nword | out | 4 | reg |
| empty, full | out | 1 | regs |
| aempty, afull | out | 1 | combinational |
Pointers rp, wp: 3-bit LFSR (bit2=MSB). nx(p) = ((p<<1)&6) | (1 ^ p[2] ^ p[1]). Sequence 0→1→3→6→5→2→4→0 (7 used; 7→7).
Memory mem[8]x8, no reset: if wreq at posedge, mem[wp]=d.
Comb: aempty = (nx(rp)==wp) & rreq & ~wreq; afull = (nx(wp)==rp) & wreq & ~rreq.
Registers (aclr=0 async → reset values; else at posedge, sclr=1 → reset values; else update):
| reg | reset | update |
|-|-|-|
| rp | 0 | rreq ? nx(rp) : rp |
| wp | 0 | wreq ? nx(wp) : wp |
| empty | 1 | aempty \| (empty & (~wreq XOR rreq)) |
| full | 0 | afull \| (full & (~rreq XOR wreq)) |
| nword | 0 | wreq&~rreq: +1; rreq&~wreq: -1 (mod 16); else hold |
Quirk: the "~a + b" terms are evaluated 1 bit wide, so they equal (~a) XOR b: e.g. empty with rreq=1,wreq=0 → empty becomes 0.
```python
nx=lambda p:((p<<1)&6)|(1^(p>>2&1)^(p>>1&1))
class M:
 def reset(s):s.m=[0]*8;s.r=s.w=s.n=s.f=0;s.e=1
 def step(s,i):
  w,r=i['wreq'],i['rreq']
  ae=int(nx(s.r)==s.w and r and not w);af=int(nx(s.w)==s.r and w and not r)
  o=dict(q=s.m[s.r],nword=s.n,empty=s.e,full=s.f,aempty=ae,afull=af)
  if w:s.m[s.w]=i['d']
  if not i['aclr'] or i['sclr']:s.r=s.w=s.n=s.f=0;s.e=1;return o
  s.e=ae|(s.e&((1-w)^r));s.f=af|(s.f&((1-r)^w))
  if w and not r:s.n=(s.n+1)&15
  if r and not w:s.n=(s.n-1)&15
  if r:s.r=nx(s.r)
  if w:s.w=nx(s.w)
  return o
```
(mem write also happens during sclr/aclr=0 if wreq=1.)
