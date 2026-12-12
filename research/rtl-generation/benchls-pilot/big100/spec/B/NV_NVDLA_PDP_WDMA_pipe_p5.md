# NV_NVDLA_PDP_WDMA_pipe_p5 (skid buffer, then bubble-collapse pipe stage)
|port|dir|w|meaning|
|-|-|-|-|
|nvdla_core_clk_orig|in|1|posedge clock|
|nvdla_core_rstn|in|1|async reset, active low|
|cv_int_wr_req_valid_d0 (V) / cv_int_wr_req_pd_d0 (D)|in|1 / 515|upstream valid / payload|
|cv_int_wr_req_ready_d0|out|1|upstream ready (a register, rd0)|
|cv_int_wr_req_valid_d1 / cv_int_wr_req_pd_d1|out|1 / 515|downstream valid / payload|
|cv_int_wr_req_ready_d1 (R)|in|1|downstream ready|

## Combinational
|signal|formula|
|-|-|
|rbc|R \| ~pv|
|catch|V & srf & ~rbc|
|sr|sv ? rbc : ~catch|
|spv|srf ? V : sv|
|spd|srf ? D : sd|

## Registers
|reg|w|reset|next (pre-edge values)|
|-|-|-|-|
|sv|1|0|sv ? ~rbc : catch|
|srf|1|1|sr|
|rd0 (= cv_int_wr_req_ready_d0)|1|1|sr|
|sd|515|none|catch ? D : sd|
|pv (= cv_int_wr_req_valid_d1)|1|0|rbc ? spv : 1|
|pd (= cv_int_wr_req_pd_d1)|515|none|(rbc & spv) ? spd : pd|
Data regs without reset power up undefined (model: 0).

```python
class M:
 def reset(s):s.sv=s.pv=0;s.srf=s.rd0=1;s.sd=s.pd=0
 def step(s,i):  # edge, then outputs of new state
  V,D,R=i['cv_int_wr_req_valid_d0'],i['cv_int_wr_req_pd_d0'],i['cv_int_wr_req_ready_d1']
  rbc=bool(R or not s.pv);c=bool(V and s.srf and not rbc)
  sr=rbc if s.sv else not c
  spv=V if s.srf else s.sv;spd=D if s.srf else s.sd
  s.sv=int(not rbc) if s.sv else int(c)
  s.srf=s.rd0=int(sr)
  if c:s.sd=D
  if rbc and spv:s.pd=spd
  s.pv=int(bool(spv)) if rbc else 1
  return{'cv_int_wr_req_ready_d0':s.rd0,'cv_int_wr_req_valid_d1':s.pv,'cv_int_wr_req_pd_d1':s.pd}
```
