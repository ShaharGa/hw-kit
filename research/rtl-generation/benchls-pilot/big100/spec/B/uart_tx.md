# uart_tx
|port|dir|w|meaning|
|-|-|-|-|
|clk|in|1|rising edge|
|rst|in|1|sync reset, high|
|baud_tick|in|1|16x tick|
|ext_data_in|in|8|byte|
|en|in|1|start request|
|tx|out|1|combinational/latched|
Registers (rst→0): st(2), c16(4), i16, c8(3), i8, d(8).
tx (comb): rst=1: holds last value (latch); else st 0→1, 1→0, 2→d[7], 3→1.
FSM (rst=0; next state is a latch, equivalent to "stay" when cond false):
|st|cond|next|
|-|-|-|
|0 IDLE|en|1|
|1 START|i16|2|
|2 DATA|i8|3|
|3 STOP|i16|0|
c16/i16 per clk: tick=0: c16 hold, i16<=0. tick=1 & st=0: c16<=0,i16<=0. tick=1 & st!=0: c16=15 → c16<=0,i16<=1; else c16++, i16<=0.
c8/i8/d per clk: st!=2: c8<=0,i8<=0,d<=ext_data_in. st=2 & tick & c16=15: c8=7 → c8<=0,i8<=1,d hold; else c8++,i8<=0,d<=d<<1 (8 bit). st=2 otherwise: hold c8,d; i8<=0.
All use pre-edge values. step returns tx for the cycle, then applies the edge.
```python
class M:
 def reset(s):s.st=s.c16=s.i16=s.c8=s.i8=s.d=0;s.tx=1
 def step(s,rst,baud_tick,ext_data_in,en):
  st=s.st
  if not rst:s.tx=(1,0,s.d>>7&1,1)[st]
  tx=s.tx
  if rst:s.st=s.c16=s.i16=s.c8=s.i8=s.d=0;return tx
  s.st=[1 if en else 0,2 if s.i16 else 1,3 if s.i8 else 2,0 if s.i16 else 3][st]
  t15=baud_tick and s.c16==15
  if st!=2:s.c8=s.i8=0;s.d=ext_data_in
  elif t15:
   if s.c8==7:s.c8=0;s.i8=1
   else:s.c8+=1;s.i8=0;s.d=s.d<<1&255
  else:s.i8=0
  if not baud_tick:s.i16=0
  elif st==0:s.c16=s.i16=0
  elif s.c16==15:s.c16=0;s.i16=1
  else:s.c16+=1;s.i16=0
  return tx
```
