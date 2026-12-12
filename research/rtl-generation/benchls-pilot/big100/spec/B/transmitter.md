# transmitter
|port|dir|w|meaning|
|-|-|-|-|
|clk|in|1|rising edge|
|pc_t|in|8|byte|
|fifo_status|in|1|enable: 0 = all regs hold|
|tx|out|1|reg, serial out|
|dma_txend|out|1|reg|
No reset. mode(2b) starts 0 (idle); tx, dma_txend, txrdy, thr(8), tsr(10), cnt, idx (32b ints) start undefined.
Each clk with fifo_status=1: thr<=pc_t, plus:
|mode|cond|actions|
|-|-|-|
|0 idle|-|tx<=1, txrdy<=1, cnt<=0, dma_txend<=1, idx<=0; if old txrdy=1: tsr<={1,thr(old),0}, mode<=1|
|1 start|cnt<=867|txrdy<=0, tx<=tsr[idx], cnt++, dma_txend<=0|
|1|else|txrdy<=0, tx<=tsr[idx], cnt<=0, idx++, mode<=2|
|2 data|cnt<=867|tx<=tsr[idx], cnt++|
|2|else, idx<8|tx<=tsr[idx], cnt<=0, idx++|
|2|else, idx>=8|tx<=tsr[idx], cnt<=0, idx<=9, mode<=3|
|3 stop|cnt<=867|tx<=tsr[idx], cnt++|
|3|else|tx<=tsr[idx], cnt<=0, dma_txend<=1, mode<=0|
```python
class M:
 def reset(s):s.m=0;s.tx=s.e=s.r=s.thr=s.t=s.c=s.i=0
 def step(s,pc_t,fifo_status):
  if fifo_status:
   m,c,i,t=s.m,s.c,s.i,s.t;s.thr,thr=pc_t,s.thr
   if m==0:
    s.tx=s.e=1;s.c=s.i=0
    if s.r:s.t=0x200|thr<<1;s.m=1
    s.r=1
   else:
    s.tx=t>>i&1;w=c>867
    if m==1:
     s.r=0
     if w:s.c=0;s.i=i+1;s.m=2
     else:s.c=c+1;s.e=0
    elif not w:s.c=c+1
    elif m==2:s.c=0;s.i,s.m=(i+1,2) if i<8 else (9,3)
    else:s.c=0;s.e=1;s.m=0
  return s.tx,s.e
```
