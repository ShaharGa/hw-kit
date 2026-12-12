# FP_SUM_BLOCK_pipe_p7 — 1-stage valid/ready pipe (bubble collapse), 96-bit payload
No parameters. Clock: posedge nvdla_core_clk. Reset: nvdla_core_rstn, async, active low.

|port|dir|w|meaning|
|-|-|-|-|
|nvdla_core_clk|in|1|clock|
|nvdla_core_rstn|in|1|async reset, low|
|stage1_pipe_in_pd_d2|in|96|input payload|
|stage1_pipe_in_vld_d2|in|1|input valid|
|stage1_pipe_in_rdy_d2|out|1|input ready (comb)|
|stage1_pipe_in_pd_d3|out|96|output payload = D|
|stage1_pipe_in_vld_d3|out|1|output valid = V|
|stage1_pipe_in_rdy_d3|in|1|output ready|

Regs: V (reset 0), D (96 b, no reset).
Comb: bc = stage1_pipe_in_rdy_d3 \| !V; stage1_pipe_in_rdy_d2 = bc.
|bc|stage1_pipe_in_vld_d2|V next|D next|
|-|-|-|-|
|1|x|stage1_pipe_in_vld_d2|stage1_pipe_in_vld_d2 ? stage1_pipe_in_pd_d2 : D|
|0|x|1|D|

```python
class M:
    def reset(s): s.V=0; s.D=0
    def step(s,i):  # returns outputs for this cycle, then clocks
        bc=int(i['stage1_pipe_in_rdy_d3'] or not s.V)
        o={'stage1_pipe_in_rdy_d2':bc,'stage1_pipe_in_pd_d3':s.D,'stage1_pipe_in_vld_d3':s.V}
        if bc:
            if i['stage1_pipe_in_vld_d2']: s.D=i['stage1_pipe_in_pd_d2']
            s.V=i['stage1_pipe_in_vld_d2']
        else: s.V=1
        return o
```
