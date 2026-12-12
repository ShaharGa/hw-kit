# NV_NVDLA_SDP_WDMA_DMAIF_pipe_p3
No parameters. Valid/ready pipe: skid buffer (input side) followed by a bubble-collapsing pipe register (output side). 515-bit payload.

## Ports
| name | dir | width | meaning |
|---|---|---|---|
| nvdla_core_clk | in | 1 | clock, rising edge |
| nvdla_core_rstn | in | 1 | async reset, active low |
| mc_int_wr_req_valid_d0 | in | 1 | upstream valid (vi) |
| mc_int_wr_req_pd_d0 | in | 515 | upstream payload (pi) |
| mc_int_wr_req_ready_d0 | out | 1 | upstream ready = register RD |
| mc_int_wr_req_valid_d1 | out | 1 | downstream valid = PV |
| mc_int_wr_req_pd_d1 | out | 515 | downstream payload = PD |
| mc_int_wr_req_ready_d1 | in | 1 | downstream ready (ro) |

## Registers
| reg | width | reset (rstn=0, async) | next value |
|---|---|---|---|
| SV skid valid | 1 | 0 | SV ? !bc : catch |
| SRF skid ready flop | 1 | 1 | sready |
| RD (ready_d0 output) | 1 | 1 | sready |
| SD skid data | 515 | none | catch ? pi : SD |
| PV pipe valid | 1 | 0 | bc ? spv : 1 |
| PD pipe data | 515 | none | (bc & spv) ? spd : PD |

## Combinational
| signal | formula |
|---|---|
| bc | ro OR NOT PV |
| catch | vi AND SRF AND NOT bc |
| sready | SV ? bc : NOT catch |
| spv | SRF ? vi : SV |
| spd | SRF ? pi : SD |

## Python reference model
```python
class M:
    def reset(s):
        s.SV,s.SRF,s.RD,s.PV=0,1,1,0
        s.SD=s.PD=0  # unreset in HW
    def step(s,i):  # outputs before the edge, then clock edge
        if not i['rstn']: s.SV,s.SRF,s.RD,s.PV=0,1,1,0
        vi,pi,ro=i['valid_d0'],i['pd_d0'],i['ready_d1']
        o=dict(ready_d0=s.RD,valid_d1=s.PV,pd_d1=s.PD)
        bc=ro or not s.PV
        catch=vi and s.SRF and not bc
        sr=bc if s.SV else not catch
        spv=vi if s.SRF else s.SV
        spd=pi if s.SRF else s.SD
        if catch: s.SD=pi
        if bc and spv: s.PD=spd
        if i['rstn']:
            s.SV=(not bc) if s.SV else catch
            s.SRF=s.RD=int(sr)
            s.PV=spv if bc else 1
        return o
```
Data registers (SD, PD) are not reset and update even while rstn=0.
