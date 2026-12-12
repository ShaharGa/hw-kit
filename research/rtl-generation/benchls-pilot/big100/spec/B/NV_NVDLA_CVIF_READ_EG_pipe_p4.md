# NV_NVDLA_CVIF_READ_EG_pipe_p4 — skid buffer followed by bubble-collapse pipe, 514-bit payload
No parameters. Clock posedge nvdla_core_clk; nvdla_core_rstn async active low.

|port|dir|w|meaning|
|-|-|-|-|
|nvdla_core_clk|in|1|clock|
|nvdla_core_rstn|in|1|async reset, low|
|dma2_pd|in|514|input payload|
|dma2_vld|in|1|input valid|
|dma2_rdy|out|1|input ready = register R|
|cvif2pdp_rd_rsp_pd|out|514|output payload = PD|
|cvif2pdp_rd_rsp_valid|out|1|output valid = PV|
|cvif2pdp_rd_rsp_ready|in|1|output ready|

Regs: SV skid valid (rst 0), SRF skid ready flop (rst 1), R (rst 1), SD skid data (514 b, no reset), PV (rst 0), PD (514 b, no reset).

Comb (current state, inputs):
|signal|formula|
|-|-|
|bc|cvif2pdp_rd_rsp_ready \| !PV|
|catch|dma2_vld & SRF & !bc|
|sready|SV ? bc : !catch|
|spv|SRF ? dma2_vld : SV|
|spd|SRF ? dma2_pd : SD|

Next state:
|reg|next|
|-|-|
|SV|SV ? !bc : catch|
|SRF, R|sready|
|SD|catch ? dma2_pd : SD|
|PV|bc ? spv : 1|
|PD|(bc & spv) ? spd : PD|

```python
class M:
    def reset(s): s.SV=0; s.SRF=s.R=1; s.SD=s.PD=0; s.PV=0
    def step(s,i):  # outputs this cycle, then clock
        v,pd=i['dma2_vld'],i['dma2_pd']
        o={'dma2_rdy':s.R,'cvif2pdp_rd_rsp_pd':s.PD,'cvif2pdp_rd_rsp_valid':s.PV}
        bc=int(i['cvif2pdp_rd_rsp_ready'] or not s.PV)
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
