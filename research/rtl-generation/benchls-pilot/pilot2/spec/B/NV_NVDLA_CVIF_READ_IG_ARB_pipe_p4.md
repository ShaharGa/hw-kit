# NV_NVDLA_CVIF_READ_IG_ARB_pipe_p4
No parameters. Valid/ready pipe: bubble-collapsing pipe register (input side) followed by a skid buffer (output side). 75-bit payload.

## Ports
| name | dir | width | meaning |
|---|---|---|---|
| nvdla_core_clk | in | 1 | clock, rising edge |
| nvdla_core_rstn | in | 1 | async reset, active low |
| bpt2arb_req3_valid | in | 1 | upstream valid (vi) |
| bpt2arb_req3_pd | in | 75 | upstream payload (pi) |
| bpt2arb_req3_ready | out | 1 | upstream ready = bc (combinational) |
| arb_src3_vld | out | 1 | downstream valid = psv |
| arb_src3_pd | out | 75 | downstream payload = psd |
| arb_src3_rdy | in | 1 | downstream ready (ro) |

## Registers
| reg | width | reset (rstn=0, async) | next value |
|---|---|---|---|
| PV pipe valid | 1 | 0 | bc ? vi : 1 |
| PD pipe data | 75 | none | (bc & vi) ? pi : PD |
| PR pipe ready | 1 | 1 | sready |
| SV skid valid | 1 | 0 | SV ? !ro : catch |
| SRF skid ready flop | 1 | 1 | sready |
| SD skid data | 75 | none | catch ? PD : SD |

## Combinational
| signal | formula |
|---|---|
| bc | PR OR NOT PV |
| catch | PV AND SRF AND NOT ro |
| sready | SV ? ro : NOT catch |
| psv | SRF ? PV : SV |
| psd | SRF ? PD : SD |

## Python reference model
```python
class M:
    def reset(s):
        s.PV,s.PR,s.SV,s.SRF=0,1,0,1
        s.PD=s.SD=0  # unreset in HW
    def step(s,i):  # outputs before the edge, then clock edge
        if not i['rstn']: s.PV,s.PR,s.SV,s.SRF=0,1,0,1
        vi,pi,ro=i['valid'],i['pd'],i['rdy']
        bc=s.PR or not s.PV
        catch=s.PV and s.SRF and not ro
        sr=ro if s.SV else not catch
        o=dict(ready=int(bool(bc)),vld=s.PV if s.SRF else s.SV,
               pd_out=s.PD if s.SRF else s.SD)
        if catch: s.SD=s.PD
        if bc and vi: s.PD=pi
        if i['rstn']:
            s.PV=vi if bc else 1
            s.SV=(not ro) if s.SV else catch
            s.PR=s.SRF=int(sr)
        return o
```
Data registers (PD, SD) are not reset and update even while rstn=0. SD captures the old PD (pre-edge value).
