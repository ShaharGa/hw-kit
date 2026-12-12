# NV_NVDLA_PDP_RDMA_IG_pipe_p3
Valid/ready pipe stage: skid buffer followed by a bubble-collapsing pipeline register. No parameters. Clock nvdla_core_clk rising edge; nvdla_core_rstn asynchronous, active low. Data width W = 79.

| port | dir | width | meaning |
|-|-|-|-|
| nvdla_core_clk | in | 1 | clock |
| nvdla_core_rstn | in | 1 | async reset, low |
| mc_int_rd_req_pd_d0 | in | 79 | input payload |
| mc_int_rd_req_valid_d0 | in | 1 | input valid |
| mc_int_rd_req_ready_d0 | out | 1 | input ready (register) |
| mc_int_rd_req_pd_d1 | out | 79 | output payload (= pipe_data) |
| mc_int_rd_req_valid_d1 | out | 1 | output valid (= pipe_valid) |
| mc_int_rd_req_ready_d1 | in | 1 | output ready |

Registers:
| reg | width | reset | next |
|-|-|-|-|
| skid_valid | 1 | 0 | skid_valid ? NOT bc : catch |
| rdy_flop | 1 | 1 | skid_ready |
| mc_int_rd_req_ready_d0 | 1 | 1 | skid_ready (always equal to rdy_flop) |
| skid_data | W | none | catch ? mc_int_rd_req_pd_d0 : hold |
| pipe_valid | 1 | 0 | bc ? sp_valid : 1 |
| pipe_data | W | none | (bc AND sp_valid) ? sp_data : hold |

Combinational (pre-edge values):
| signal | formula |
|-|-|
| bc | mc_int_rd_req_ready_d1 OR NOT pipe_valid |
| catch | mc_int_rd_req_valid_d0 AND rdy_flop AND NOT bc |
| skid_ready | skid_valid ? bc : NOT catch |
| sp_valid | rdy_flop ? mc_int_rd_req_valid_d0 : skid_valid |
| sp_data | rdy_flop ? mc_int_rd_req_pd_d0 : skid_data |

Outputs: mc_int_rd_req_valid_d1 = pipe_valid, mc_int_rd_req_pd_d1 = pipe_data, mc_int_rd_req_ready_d0 = its register.

```python
class M:
  def reset(s):
    s.sv=0;s.rf=1;s.rdy=1;s.sd=0;s.pv=0;s.pd=0  # sd,pd have no HW reset
  def step(s,ivld,ipd,ordy):
    bc=ordy or not s.pv
    catch=ivld and s.rf and not bc
    sr=bc if s.sv else (not catch)
    spv=ivld if s.rf else s.sv
    spd=ipd if s.rf else s.sd
    s.sv=int((not bc) if s.sv else catch)
    if catch: s.sd=ipd
    if bc and spv: s.pd=spd
    s.pv=int(spv if bc else 1)
    s.rf=s.rdy=int(sr)
    return dict(ovld=s.pv,opd=s.pd,irdy=s.rdy)
```
Model mapping: ivld=mc_int_rd_req_valid_d0, ipd=mc_int_rd_req_pd_d0, ordy=mc_int_rd_req_ready_d1, ovld=mc_int_rd_req_valid_d1, opd=mc_int_rd_req_pd_d1, irdy=mc_int_rd_req_ready_d0. Returned values are post-edge.
