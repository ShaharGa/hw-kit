# NV_NVDLA_CVIF_WRITE_IG_CVT_pipe_p3
Valid/ready pipe stage: skid buffer followed by a bubble-collapsing pipeline register. No parameters. Clock nvdla_core_clk rising edge; nvdla_core_rstn asynchronous, active low. Data width W = 70.

| port | dir | width | meaning |
|-|-|-|-|
| nvdla_core_clk | in | 1 | clock |
| nvdla_core_rstn | in | 1 | async reset, low |
| axi_cmd_pd | in | 70 | input payload |
| axi_cmd_vld | in | 1 | input valid |
| axi_cmd_rdy | out | 1 | input ready (register) |
| axi_aw_pd | out | 70 | output payload (= pipe_data) |
| cvif2noc_axi_aw_awvalid | out | 1 | output valid (= pipe_valid) |
| cvif2noc_axi_aw_awready | in | 1 | output ready |

Registers:
| reg | width | reset | next |
|-|-|-|-|
| skid_valid | 1 | 0 | skid_valid ? NOT bc : catch |
| rdy_flop | 1 | 1 | skid_ready |
| axi_cmd_rdy | 1 | 1 | skid_ready (always equal to rdy_flop) |
| skid_data | W | none | catch ? axi_cmd_pd : hold |
| pipe_valid | 1 | 0 | bc ? sp_valid : 1 |
| pipe_data | W | none | (bc AND sp_valid) ? sp_data : hold |

Combinational (pre-edge values):
| signal | formula |
|-|-|
| bc | cvif2noc_axi_aw_awready OR NOT pipe_valid |
| catch | axi_cmd_vld AND rdy_flop AND NOT bc |
| skid_ready | skid_valid ? bc : NOT catch |
| sp_valid | rdy_flop ? axi_cmd_vld : skid_valid |
| sp_data | rdy_flop ? axi_cmd_pd : skid_data |

Outputs: cvif2noc_axi_aw_awvalid = pipe_valid, axi_aw_pd = pipe_data, axi_cmd_rdy = its register.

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
Model mapping: ivld=axi_cmd_vld, ipd=axi_cmd_pd, ordy=cvif2noc_axi_aw_awready, ovld=cvif2noc_axi_aw_awvalid, opd=axi_aw_pd, irdy=axi_cmd_rdy. Returned values are post-edge.
