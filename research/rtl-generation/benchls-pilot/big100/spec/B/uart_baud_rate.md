# uart_baud_rate
| port | dir | w | meaning |
|-|-|-|-|
| clk | in | 1 | posedge |
| rst | in | 1 | sync, active high |
| baud_division | in | 32 | terminal count |
| en | in | 1 | enable |
| baud_tick | out | 1 | reg |

Regs reset 0: t, d (1b), cnt (32b), baud_tick. Each edge: t=en, d=t_old.
| priority | condition | cnt | tick |
|-|-|-|-|
| 1 | div==0 | 0 | 0 |
| 2 | en==1 & d==0 | 1 | hold |
| 3 | cnt==div | 0 | 1 |
| 4 | else | cnt+1 mod 2^32 | 0 |

```python
class M:
    def reset(s): s.t=s.d=s.c=s.k=0
    def step(s,i):
        e,v=i['en'],i['baud_division']
        if v==0: s.c=s.k=0
        elif e and not s.d: s.c=1
        elif s.c==v: s.c,s.k=0,1
        else: s.c,s.k=(s.c+1)%2**32,0
        s.d,s.t=s.t,e
        return {'baud_tick':s.k}
```
