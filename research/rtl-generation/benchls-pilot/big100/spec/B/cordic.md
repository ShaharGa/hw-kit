# cordic — bit-serial CORDIC (WIDTH=16)
|port|dir|w|meaning|
|-|-|-|-|
|clk|in|1|posedge|
|sclr|in|1|sync reset, active high|
|xi,yi,zi|in|1|serial inputs (LSB first)|
|rot|in|1|1=rotation mode|
|valid|out|1|=rnm|
|xo,yo,zo|out|1|x[0],y[0],z[0]|

Regs (reset value): rn 4b (0), bl 4b (15), se (0), rnm (0), x,y,z,zrom 16b (0), d (0), lx,ly (0), carries cx,cy,cz (0).
Comb (old state): first=(bl==15); xs = se?lx:x[rn]; ys = se?ly:y[rn].
Serial add/sub cell (a,b,sub,c): b'=b^sub; ci = first?sub:c; sum=a^b'^ci; c_next=maj(a,b',ci).
X: a=x[0], b=ys, sub=d. Y: a=y[0], b=xs, sub=!d. Z: a=z[0], b=zrom[0], sub=d.

Updates per edge (non-reset):
|reg|rule|
|-|-|
|bl|bl-1 (wrap)|
|se|bl==0: 0; elif bl==rn: 1|
|rnm|bl==0: (rn==12)|
|rn|bl==0: rnm?0:rn+1|
|d|bl==0: rot ? !(rnm?zi:zsum) : (rnm?yi:ysum)|
|x,y,z|{(rnm?xi:xsum),x[15:1]} etc.|
|lx,ly|xs,ys|
|zrom|bl==0: ROM[rn]; else zrom>>1|

ROM (hex): 13:3243, 0:1DAC, 1:0FAD, 2:07F5, 3:03FE, 4:01FF, 5:00FF, 6:007F, 7:003F, 8:001F, 9:000F, 10:0007, 11:0003, 12:0001, 14,15:0000.

```python
R={13:0x3243,0:0x1DAC,1:0xFAD,2:0x7F5,3:0x3FE,4:0x1FF,5:0xFF,6:0x7F,7:0x3F,8:0x1F,9:0xF,10:7,11:3,12:1,14:0,15:0}
class M:
    def reset(s): s.rn=0;s.bl=15;s.se=s.rnm=s.x=s.y=s.z=s.zr=s.d=s.lx=s.ly=0;s.c=[0,0,0]
    def step(s,i):
        f=s.bl==15; b=lambda v,k:v>>k&1
        xs=s.lx if s.se else b(s.x,s.rn); ys=s.ly if s.se else b(s.y,s.rn)
        S=[]
        for k,(a,bb,sb) in enumerate([(s.x&1,ys,s.d),(s.y&1,xs,1-s.d),(s.z&1,s.zr&1,s.d)]):
            bb^=sb; ci=sb if f else s.c[k]
            S.append(a^bb^ci); s.c[k]=(a&bb)|(a&ci)|(bb&ci)
        o=dict(valid=s.rnm,xo=s.x&1,yo=s.y&1,zo=s.z&1)
        n=s.rnm; z0=s.bl==0
        nx,ny,nz=(i['xi'],i['yi'],i['zi']) if n else S
        if z0: s.d=(1-nz) if i['rot'] else ny
        s.x=nx<<15|s.x>>1; s.y=ny<<15|s.y>>1; s.z=nz<<15|s.z>>1
        s.lx,s.ly=xs,ys
        s.zr=R[s.rn] if z0 else s.zr>>1
        if z0: s.se=0; s.rnm=int(s.rn==12); s.rn=0 if n else s.rn+1
        elif s.bl==s.rn: s.se=1
        s.bl=(s.bl-1)&15
        return o  # o = outputs before edge
```
