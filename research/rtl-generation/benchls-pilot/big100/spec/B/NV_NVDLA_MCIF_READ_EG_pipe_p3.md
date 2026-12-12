# NV_NVDLA_MCIF_READ_EG_pipe_p3 — skid buffer + pipe stage
No parameters.
| port | dir | w | meaning |
|-|-|-|-|
| nvdla_core_clk | in | 1 | posedge |
| nvdla_core_rstn | in | 1 | async reset, active low |
| dma1_pd | in | 514 | input payload |
| dma1_vld | in | 1 | input valid |
| dma1_rdy | out | 1 | input ready (reg) |
| mcif2sdp_rd_rsp_pd | out | 514 | = pd reg |
| mcif2sdp_rd_rsp_valid | out | 1 | = pv reg |
| mcif2sdp_rd_rsp_ready | in | 1 | output ready |
Registers:
| reg | w | reset | update at posedge |
|-|-|-|-|
| sv | 1 | 0 | sv ? ~bc : catch |
| srf | 1 | 1 | sr |
| dma1_rdy | 1 | 1 | sr |
| sd | 514 | none | catch ? dma1_pd : sd |
| pv | 1 | 0 | bc ? spv : 1 |
| pd | 514 | none | (bc & spv) ? spd : pd |
Combinational:
| signal | formula |
|-|-|
| bc | mcif2sdp_rd_rsp_ready \| ~pv |
| catch | dma1_vld & srf & ~bc |
| sr | sv ? bc : ~catch |
| spv | srf ? dma1_vld : sv |
| spd | srf ? dma1_pd : sd |
Assertions are not part of the function.
```python
class M:
 def reset(s):s.sv=0;s.srf=s.rdy=1;s.sd=s.pd=0;s.pv=0
 def step(s,i):
  v,d=i['dma1_vld'],i['dma1_pd']
  o=dict(dma1_rdy=s.rdy,mcif2sdp_rd_rsp_pd=s.pd,mcif2sdp_rd_rsp_valid=s.pv)
  bc=i['mcif2sdp_rd_rsp_ready'] or not s.pv
  c=v and s.srf and not bc
  sr=bc if s.sv else not c
  spv=v if s.srf else s.sv;spd=d if s.srf else s.sd
  s.sv=int(not bc if s.sv else c)
  if c:s.sd=d
  if bc and spv:s.pd=spd
  s.pv=int(spv if bc else 1);s.srf=s.rdy=int(sr)
  return o
```
