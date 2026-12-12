# axi_ad7616_pif — AD7616 parallel interface
Parameter: UP_ADDRESS_WIDTH=14 (unused). Constant NB=16 (nr_rd_burst, never changes).
| port | dir | w | meaning |
|-|-|-|-|
| clk | in | 1 | posedge |
| rstn | in | 1 | sync, active low (resets st, wc, bc, cc only) |
| cs_n | out | 1 | st==IDLE |
| db_o | out | 16 | = wr_data |
| db_i | in | 16 | bus read data |
| db_t | out | 1 | ~wed |
| rd_n, wr_n | out | 1 | see below |
| adc_data_0..15 | out | 16 each | regs |
| adc_valid | out | 1 | reg av |
| end_of_conv | in | 1 | |
| burst_length | in | 5 | |
| rd_req, wr_req | in | 1 | |
| wr_data | in | 16 | |
| rd_data | out | 16 | reg |
| rd_valid | out | 1 | reg |
All registers power up 0. States: IDLE0 CS_LOW1 C0L2 C0H3 C1L4 C1H5 CS_HIGH6 (7→IDLE).
FSM (wc = width counter 2b, bc = burst counter 5b, cc = channel counter 5b):
| st | cond | next |
|-|-|-|
| IDLE | end_of_conv\|rd_req\|wr_req | CS_LOW else IDLE |
| CS_LOW | — | C0L |
| C0L | wc==3 | C0H else C0L |
| C0H | wc==3 & (wed\|red) | CS_HIGH |
| C0H | wc==3 & !(wed\|red) | C1L |
| C0H | wc!=3 | C0H |
| C1L | wc==3 | C1H else C1L |
| C1H | wc==3 | CS_HIGH else C1H |
| CS_HIGH | burst_length==bc \| cc==16 | IDLE else C0L |
Comb: rvs = (st∈{C0H,C1H}) & (red\|cv); new = rvs & ~rvd; rd_n=0 iff (st==C0L & (cv\|red)) \| st==C1L; wr_n=0 iff st==C0L & wed; adc_valid=av.
Registers (posedge, pre-edge values):
| reg | update |
|-|-|
| wc | st∈{2,3,4,5} ? wc+1 : 0; rst 0 |
| bc | st==CS_HIGH: bc+1; st==IDLE: 0; else hold; rst 0 |
| wd, rdq | wr_req, rd_req |
| we, re | wr_req&~wd, rd_req&~rdq |
| wed, red | we, re |
| cv | if st==IDLE: end_of_conv |
| cc | new&cv: cc+1; elif cc==16: 0; rst 0 |
| adc_data_k | if new&cv & cc==k (k 0..15): rd_data (old rd_data value) |
| rd_data | new ? db_i : hold |
| rvd | rvs |
| rd_valid | new |
| av | cc==16 & rd_valid |
```python
class M:
 def reset(s):
  for k in 'st wc bc wd rdq we re wed red cv cc rd rvd rv av'.split():setattr(s,k,0)
  s.ad=[0]*16
 def step(s,i):
  st=s.st;eoc=i['end_of_conv']
  rvs=int(st in(3,5)and(s.red or s.cv));new=rvs&(1-s.rvd)
  o=dict(cs_n=int(st==0),db_o=i['wr_data'],db_t=1-s.wed,rd_n=int(not((st==2 and(s.cv or s.red))or st==4)),wr_n=int(not(st==2 and s.wed)),adc_valid=s.av,rd_data=s.rd,rd_valid=s.rv)
  for k in range(16):o['adc_data_%d'%k]=s.ad[k]
  w3=s.wc==3
  n={0:1 if eoc or i['rd_req']or i['wr_req']else 0,1:2,2:3 if w3 else 2,3:(6 if s.wed or s.red else 4)if w3 else 3,4:5 if w3 else 4,5:6 if w3 else 5,6:0 if i['burst_length']==s.bc or s.cc==16 else 2}.get(st,0)
  wc=(s.wc+1)&3 if 2<=st<=5 else 0
  bc=(s.bc+1)&31 if st==6 else(0 if st==0 else s.bc)
  if new and s.cv:
   if s.cc<16:s.ad[s.cc]=s.rd
   cc=(s.cc+1)&31
  else:cc=0 if s.cc==16 else s.cc
  s.av=int(s.cc==16 and s.rv);s.rv=new
  if new:s.rd=i['db_i']
  s.rvd=rvs
  if st==0:s.cv=eoc
  s.wed,s.red=s.we,s.re
  s.we=int(i['wr_req']and not s.wd);s.re=int(i['rd_req']and not s.rdq)
  s.wd,s.rdq=i['wr_req'],i['rd_req']
  if not i['rstn']:n=wc=bc=cc=0
  s.st,s.wc,s.bc,s.cc=n,wc,bc,cc;return o
```
