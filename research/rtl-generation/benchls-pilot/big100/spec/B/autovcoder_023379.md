# autovcoder_023379 (nibble frequency counter, one-shot)
|port|dir|w|meaning|
|-|-|-|-|
|CLK|in|1|posedge clock|
|nRST|in|1|async reset, active low|
|CHARACTER_IN|in|28|7 nibbles N0=[3:0] .. N6=[27:24]|
|FREQUENT_OUT|out|16|{f4,f3,f2,f1} (f1 in bits 3:0)|

## Registers
|reg|width|reset|
|-|-|-|
|cnt|12|1|
|tc|4|0|
|f1,f2,f3,f4|4 each|0|

## Update per posedge (all decisions use pre-edge values)
If cnt >= 15: nothing changes (frozen forever until reset). Else cnt <= cnt+1, and:
|cnt (pre-edge)|tc <=|counter action|
|-|-|-|
|1,3,5,7,9,11,13 (=2k+1)|N_k of CHARACTER_IN (k=0..6)|none|
|2,4,6,8,10,12,14 (=2k+2)|N_k of CHARACTER_IN|increment by tc (old value), table below|
|other|hold|none|

|old tc|increment (mod 16)|
|-|-|
|1010 (0xA)|f1|
|1011 (0xB)|f2|
|1100 (0xC)|f3|
|1101 (0xD)|f4|
|other|none|
(`#1` intra-assignment delays in the source are ignored; plain non-blocking.)
FREQUENT_OUT is combinational = {f4,f3,f2,f1}.

```python
class M:
 def reset(s):s.cnt=1;s.tc=0;s.f=[0,0,0,0]
 def step(s,i):  # edge, then outputs
  c=s.cnt
  if c<15:
   k=(c-1)//2;nib=i['CHARACTER_IN']>>(4*k)&15
   if c%2==0 and 10<=s.tc<=13:s.f[s.tc-10]=(s.f[s.tc-10]+1)&15
   s.tc=nib;s.cnt=c+1
  return{'FREQUENT_OUT':s.f[0]|s.f[1]<<4|s.f[2]<<8|s.f[3]<<12}
```
