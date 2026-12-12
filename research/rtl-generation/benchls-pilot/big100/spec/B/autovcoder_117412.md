# autovcoder_117412
No parameters. Two clocks, rising edge: clock_25 (FSM), clock_maior (sprite load). rst synchronous active high.
|port|dir|w|meaning|
|-|-|-|-|
|clock_25, clock_maior|in|1|clocks|
|rst|in|1|reset (high)|
|v0..v3|in|16 each|sprite presence vectors|
|sp0..sp3|in|5 each|sprite colour index|
|data_color|in|24|colour write data|
|att_color|in|1|request colour table reload|
|red, green, blue|out|8 each|pixel colour|
State: st(2), el(5), cnt(4) [clock_25, rst→0]; CM[0..31]×24b colour memory, S[0..3]×16b, P[0..3]×5b, start [clock_maior, no reset].
States: 0 Inicio, 1 Atualizando, 2 Enviando, 3 Sync.
Combinational next values (ns, nel, ncnt) and white flag:
|st|cond|ns|nel|ncnt|white|
|-|-|-|-|-|-|
|0|-|1|el|cnt|1|
|1|el=31|3|0|cnt|1|
|1|el≠31|1|el+1|cnt|1|
|3|start & cnt=15|2|el|cnt|1|
|3|start & cnt≠15|3|el|cnt+1|1|
|3|!start|3|el|cnt|1|
|2|att_color|1|0|cnt|1|
|2|!att_color|2|el+1 (mod 32)|cnt|see below|
In st=2 & !att_color: b=15-el[3:0]; first k in 0,1,2,3 with S[k][b]=1 gives sel=P[k], white=0; none → white=1.
Outputs: white → all 0; else red=CM[sel][23:16], green=CM[sel][15:8], blue=CM[sel][7:0].
clock_25 edge: rst → st=el=cnt=0 (no memory write). Else st,el,cnt <= ns,nel,ncnt; and if ns=1: CM[nel] <= data_color.
clock_maior edge, only when rst=0 (else hold): S[k]<=vk, P[k]<=spk, start <= (ns==3).
cnt is never cleared except by rst: once it reaches 15 it stays 15.
```python
class M:
 def reset(s):s.st=s.el=s.cnt=s.start=0;s.CM=[0]*32;s.S=[0]*4;s.P=[0]*4
 def comb(s,att):
  st,el,c=s.st,s.el,s.cnt;w,sel=1,0
  if st==0:r=(1,el,c)
  elif st==1:r=(3,0,c) if el==31 else (1,el+1,c)
  elif st==3:r=((2,el,c) if c==15 else (3,el,c+1)) if s.start else (3,el,c)
  elif att:r=(1,0,c)
  else:
   r=(2,(el+1)&31,c);b=15-(el&15)
   for k in range(4):
    if s.S[k]>>b&1:w,sel=0,s.P[k];break
  x=0 if w else s.CM[sel];return r,(x>>16,x>>8&255,x&255)
 def step(s,clk,rst,v,sp,data_color,att_color):# clk:'25' or 'maior'; returns pre-edge rgb
  (ns,nel,nc),o=s.comb(att_color)
  if clk=='25':
   if rst:s.st=s.el=s.cnt=0
   else:
    s.st,s.el,s.cnt=ns,nel,nc
    if ns==1:s.CM[nel]=data_color
  elif not rst:s.S=list(v);s.P=list(sp);s.start=int(ns==3)
  return o
```
