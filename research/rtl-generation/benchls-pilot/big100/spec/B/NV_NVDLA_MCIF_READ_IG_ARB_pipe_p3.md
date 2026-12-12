# NV_NVDLA_MCIF_READ_IG_ARB_pipe_p3 (bubble-collapse pipe stage, then skid buffer)
|port|dir|w|meaning|
|-|-|-|-|
|nvdla_core_clk|in|1|posedge clock|
|nvdla_core_rstn|in|1|async reset, active low|
|bpt2arb_req2_valid / bpt2arb_req2_pd|in|1 / 75|upstream valid / payload|
|bpt2arb_req2_ready|out|1|upstream ready|
|arb_src2_vld / arb_src2_pd|out|1 / 75|downstream valid / payload|
|arb_src2_rdy|in|1|downstream ready (R)|

## Registers
|reg|w|reset|next (pre-edge values)|
|-|-|-|-|
|pv|1|0|rbc ? bpt2arb_req2_valid : 1|
|pd|75|none|(rbc & bpt2arb_req2_valid) ? bpt2arb_req2_pd : pd|
|sv|1|0|sv ? ~R : catch|
|srf|1|1|sr|
|pr|1|1|sr (always equals srf)|
|sd|75|none|catch ? pd : sd|

## Combinational
|signal|formula|
|-|-|
|rbc|pr \| ~pv|
|catch|pv & srf & ~R|
|sr|sv ? R : ~catch|
|bpt2arb_req2_ready|rbc|
|arb_src2_vld|srf ? pv : sv|
|arb_src2_pd|srf ? pd : sd|
Data regs without reset power up undefined (model: 0).

```python
class M:
 def reset(s):s.pv=s.sv=0;s.srf=s.pr=1;s.pd=s.sd=0
 def out(s):
  return{'bpt2arb_req2_ready':int(s.pr or not s.pv),
   'arb_src2_vld':s.pv if s.srf else s.sv,'arb_src2_pd':s.pd if s.srf else s.sd}
 def step(s,i):  # edge, then outputs of new state
  R=i['arb_src2_rdy'];v=i['bpt2arb_req2_valid']
  rbc=s.pr or not s.pv;c=s.pv and s.srf and not R
  sr=R if s.sv else (not c)
  pv=v if rbc else 1;pd=i['bpt2arb_req2_pd'] if rbc and v else s.pd
  s.sd=s.pd if c else s.sd
  s.sv=int(not R) if s.sv else int(bool(c))
  s.srf=s.pr=int(bool(sr));s.pv=int(bool(pv));s.pd=pd
  return s.out()
```
