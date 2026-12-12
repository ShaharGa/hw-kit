# NV_NVDLA_SDP_MRDMA_IG_pipe_p4 — skid buffer followed by bubble-collapse pipe, 79-bit payload
No parameters. Clock posedge nvdla_core_clk; nvdla_core_rstn async active low.

|port|dir|w|meaning|
|-|-|-|-|
|nvdla_core_clk|in|1|clock|
|nvdla_core_rstn|in|1|async reset, low|
|cv_int_rd_req_pd_d0|in|79|input payload|
|cv_int_rd_req_valid_d0|in|1|input valid|
|cv_int_rd_req_ready_d0|out|1|input ready = register R|
|cv_int_rd_req_pd_d1|out|79|output payload = PD|
|cv_int_rd_req_valid_d1|out|1|output valid = PV|
|cv_int_rd_req_ready_d1|in|1|output ready|

Regs: SV skid valid (rst 0), SRF skid ready flop (rst 1), R (rst 1), SD skid data (79 b, no reset), PV (rst 0), PD (79 b, no reset).

Comb (current state, inputs):
|signal|formula|
|-|-|
|bc|cv_int_rd_req_ready_d1 \| !PV|
|catch|cv_int_rd_req_valid_d0 & SRF & !bc|
|sready|SV ? bc : !catch|
|spv|SRF ? cv_int_rd_req_valid_d0 : SV|
|spd|SRF ? cv_int_rd_req_pd_d0 : SD|

Next state:
|reg|next|
|-|-|
|SV|SV ? !bc : catch|
|SRF, R|sready|
|SD|catch ? cv_int_rd_req_pd_d0 : SD|
|PV|bc ? spv : 1|
|PD|(bc & spv) ? spd : PD|

```python
class M:
    def reset(s): s.SV=0; s.SRF=s.R=1; s.SD=s.PD=0; s.PV=0
    def step(s,i):  # outputs this cycle, then clock
        v,pd=i['cv_int_rd_req_valid_d0'],i['cv_int_rd_req_pd_d0']
        o={'cv_int_rd_req_ready_d0':s.R,'cv_int_rd_req_pd_d1':s.PD,'cv_int_rd_req_valid_d1':s.PV}
        bc=int(i['cv_int_rd_req_ready_d1'] or not s.PV)
        c=int(v and s.SRF and not bc)
        sr=bc if s.SV else 1-c
        spv=v if s.SRF else s.SV; spd=pd if s.SRF else s.SD
        s.SV=(1-bc) if s.SV else c
        s.SRF=s.R=sr
        if c: s.SD=pd
        if bc and spv: s.PD=spd
        s.PV=spv if bc else 1
        return o
```
