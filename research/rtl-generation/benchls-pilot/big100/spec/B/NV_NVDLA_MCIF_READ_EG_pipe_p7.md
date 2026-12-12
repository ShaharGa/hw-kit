# NV_NVDLA_MCIF_READ_EG_pipe_p7 — skid buffer + bubble-collapsing pipe stage, 514-bit payload
No parameters. Clock: rising `nvdla_core_clk`. Reset: `nvdla_core_rstn` active-LOW, **asynchronous**, on control flops only; data flops have no reset. Assertion blocks are simulation-only (ignore).

| port | dir | width | meaning |
|---|---|---|---|
| nvdla_core_clk | in | 1 | clock |
| nvdla_core_rstn | in | 1 | async reset, active low |
| dma5_pd | in | 514 | input payload |
| dma5_vld | in | 1 | input valid |
| dma5_rdy | out | 1 | input ready (register) |
| mcif2sdp_b_rd_rsp_pd | out | 514 | output payload (= pipe_data) |
| mcif2sdp_b_rd_rsp_valid | out | 1 | output valid (= pipe_valid) |
| mcif2sdp_b_rd_rsp_ready | in | 1 | output ready |

## Combinational
| signal | formula |
|---|---|
| bc (pipe ready, bubble collapse) | rsp_ready \| !pipe_valid |
| catch | dma5_vld & ready_flop & !bc |
| skid_ready | skid_valid ? bc : !catch |
| sp_valid | ready_flop ? dma5_vld : skid_valid |
| sp_data | ready_flop ? dma5_pd : skid_data |

## Registers
| reg | width | reset | next |
|---|---|---|---|
| skid_valid | 1 | 0 | skid_valid ? !bc : catch |
| ready_flop | 1 | 1 | skid_ready |
| dma5_rdy | 1 | 1 | skid_ready (always equal to ready_flop) |
| skid_data | 514 | none | catch ? dma5_pd : hold |
| pipe_valid | 1 | 0 | bc ? sp_valid : 1 |
| pipe_data | 514 | none | (bc & sp_valid) ? sp_data : hold |

## Python model
```python
class M:
  def __init__(s): s.sd=0; s.pd=0; s.reset()
  def reset(s): s.sv=0; s.rf=1; s.rdy=1; s.pv=0  # data regs untouched
  def step(s,i):  # i: dma5_pd, dma5_vld, mcif2sdp_b_rd_rsp_ready
    vld,pd=i['dma5_vld'],i['dma5_pd']
    bc=int(i['mcif2sdp_b_rd_rsp_ready'] or not s.pv)
    catch=int(vld and s.rf and not bc)
    sr=bc if s.sv else int(not catch)
    spv=vld if s.rf else s.sv
    spd=pd if s.rf else s.sd
    nsv=int(not bc) if s.sv else catch
    if catch: s.sd=pd
    if bc and spv: s.pd=spd
    s.pv=spv if bc else 1
    s.sv=nsv; s.rf=sr; s.rdy=sr
    return dict(dma5_rdy=s.rdy,mcif2sdp_b_rd_rsp_valid=s.pv,mcif2sdp_b_rd_rsp_pd=s.pd)
```
Outputs are all registered, returned after the edge.
