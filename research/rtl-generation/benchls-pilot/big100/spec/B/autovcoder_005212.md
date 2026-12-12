# autovcoder_005212 — DDR ODT generator (full-rate configuration)
Params (values used): DWIDTH_RATIO=2 (full rate), TCL_BUS_WIDTH=4, CAS_WR_LAT_BUS_WIDTH=4.
Clock: rising `ctl_clk`. Reset: `ctl_reset_n` active-LOW, **asynchronous**, all registers -> 0. (Sequential despite the category label.)

| port | dir | width | meaning |
|---|---|---|---|
| ctl_clk | in | 1 | clock |
| ctl_reset_n | in | 1 | async reset, active low |
| mem_tcl | in | 4 | CAS latency CL |
| mem_cas_wr_lat | in | 4 | CAS write latency CWL |
| do_write | in | 1 | write command |
| do_read | in | 1 | read command |
| int_odt_l | out | 1 | = odt reg |
| int_odt_h | out | 1 | = odt reg (same as int_odt_l) |

## Combinational
| signal | formula |
|---|---|
| rd (int_do_read) | (diff > 1, unsigned) ? do_read_r : do_read |

## Registers (all next values from pre-edge values)
| reg | width | reset | update (priority order) |
|---|---|---|---|
| diff | 4 | 0 | (mem_tcl - mem_cas_wr_lat) mod 16 |
| do_read_r | 1 | 0 | do_read |
| wc (write count) | 3 | 0 | do_write -> 1; elif wc==4 -> 0; elif wc>0 -> wc+1; else 0 |
| rc (read count) | 3 | 0 | rd -> 1; elif rc==4 -> 0; elif rc>0 -> rc+1; else 0 |
| odt | 1 | 0 | do_write \| rd \| wc>0 \| rc>0 -> 1; else 0 |
(A delayed copy of odt exists in the RTL but drives nothing in this configuration.)

## Python model
```python
class M:
  def reset(s): s.diff=s.rr=s.wc=s.rc=s.odt=0
  def step(s,i):
    rd=s.rr if s.diff>1 else i['do_read']
    def cnt(c,start):
      if start: return 1
      if c==4: return 0
      return c+1 if c>0 else 0
    nodt=int(bool(i['do_write'] or rd or s.wc>0 or s.rc>0))
    s.wc=cnt(s.wc,i['do_write']); s.rc=cnt(s.rc,rd)
    s.diff=(i['mem_tcl']-i['mem_cas_wr_lat'])&15
    s.rr=i['do_read']; s.odt=nodt
    return dict(int_odt_l=s.odt,int_odt_h=s.odt)  # after the edge
```
