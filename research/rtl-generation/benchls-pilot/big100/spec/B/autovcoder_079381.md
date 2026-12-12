# autovcoder_079381 (LCD text sequencer, two clocks)
|port|dir|w|meaning|
|-|-|-|-|
|rst|in|1|sync reset of estado (clk2 domain), active high|
|clk2|in|1|posedge: estado update|
|clk_20m|in|1|NEGEDGE: nestado update|
|wrmenu|in|1|start|
|down, up|in|1|unused|
|dbi|out|8|character code (latched)|
|wr|out|1|write strobe|
|dr|out|1|address strobe|
|direc|out|8|address (latched)|

## Registers (7-bit), power-up value 0
- nestado, at every negedge clk_20m (from current estado):
|estado|condition|nestado|
|-|-|-|
|0|wrmenu=1|51|
|0|wrmenu=0|0|
|51|-|1|
|50|-|0|
|other|-|estado+1 (mod 128)|
- estado, at every posedge clk2: 0 if rst else nestado.
Reachable states are 0..51.

## Outputs, decoded from estado (C = string position)
|estado|wr|dr|dbi|direc|
|-|-|-|-|-|
|0|0|0|hold|hold|
|1,2,3|0|1|hold|0x81|
|21|0|1|hold|0x96|
|38|0|1|hold|0xD8|
|51|0|1|hold|0x01|
|4..20|1|0|ASCII of "Usuario no existe"[estado-4]|hold|
|22..37|1|0|ASCII of "Intente de nuevo"[estado-22]|hold|
|39..50|1|0|ASCII of "Presione (0)"[estado-39]|hold|
|52..127 (unreachable)|hold|hold|hold|hold|
"hold" = transparent-latch behaviour: keeps the last value assigned (dbi/direc power-up undefined, model 0; wr power-up 0). Since estado only changes at posedge clk2, these act as values updated right after that edge.

```python
S={4:"Usuario no existe",22:"Intente de nuevo",39:"Presione (0)"}
D={1:0x81,2:0x81,3:0x81,21:0x96,38:0xD8,51:1}
class M:
 def reset(s):s.e=s.n=0;s.dbi=s.direc=s.wr=s.dr=0;s.dec()
 def dec(s):
  e=s.e
  if e==0:s.wr=s.dr=0
  elif e in D:s.direc=D[e];s.wr,s.dr=0,1
  else:
   for b,t in S.items():
    if b<=e<b+len(t):s.dbi=ord(t[e-b]);s.wr,s.dr=1,0
 def negedge_clk_20m(s,i):
  e=s.e;s.n=(51 if i['wrmenu'] else 0) if e==0 else 1 if e==51 else 0 if e==50 else (e+1)&127
 def posedge_clk2(s,i):
  s.e=0 if i['rst'] else s.n;s.dec()
  return{'dbi':s.dbi,'wr':s.wr,'dr':s.dr,'direc':s.direc}
```
