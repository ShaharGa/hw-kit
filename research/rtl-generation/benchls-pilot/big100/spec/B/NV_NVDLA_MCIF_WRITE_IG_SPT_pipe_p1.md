# NV_NVDLA_MCIF_WRITE_IG_SPT_pipe_p1 — 1-stage valid/ready pipe (bubble collapse), 77-bit payload
No parameters. Clock: posedge nvdla_core_clk. Reset: nvdla_core_rstn, async, active low.

|port|dir|w|meaning|
|-|-|-|-|
|nvdla_core_clk|in|1|clock|
|nvdla_core_rstn|in|1|async reset, low|
|arb2spt_cmd_pd|in|77|input payload|
|arb2spt_cmd_valid|in|1|input valid|
|arb2spt_cmd_ready|out|1|input ready (comb)|
|spt_cmd_pd|out|77|output payload = D|
|spt_cmd_vld|out|1|output valid = V|
|spt_cmd_rdy|in|1|output ready|

Regs: V (reset 0), D (77 b, no reset).
Comb: bc = spt_cmd_rdy \| !V; arb2spt_cmd_ready = bc.
|bc|arb2spt_cmd_valid|V next|D next|
|-|-|-|-|
|1|x|arb2spt_cmd_valid|arb2spt_cmd_valid ? arb2spt_cmd_pd : D|
|0|x|1|D|

```python
class M:
    def reset(s): s.V=0; s.D=0
    def step(s,i):  # returns outputs for this cycle, then clocks
        bc=int(i['spt_cmd_rdy'] or not s.V)
        o={'arb2spt_cmd_ready':bc,'spt_cmd_pd':s.D,'spt_cmd_vld':s.V}
        if bc:
            if i['arb2spt_cmd_valid']: s.D=i['arb2spt_cmd_pd']
            s.V=i['arb2spt_cmd_valid']
        else: s.V=1
        return o
```
