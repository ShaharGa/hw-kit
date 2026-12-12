# NV_NVDLA_CVIF_READ_IG_ARB_pipe_p8 — bubble-collapse pipe followed by skid buffer, 75-bit payload
No parameters. Clock posedge nvdla_core_clk; nvdla_core_rstn async active low.

|port|dir|w|meaning|
|-|-|-|-|
|nvdla_core_clk|in|1|clock|
|nvdla_core_rstn|in|1|async reset, low|
|bpt2arb_req7_pd|in|75|input payload|
|bpt2arb_req7_valid|in|1|input valid|
|bpt2arb_req7_ready|out|1|input ready (comb = bc)|
|arb_src7_pd|out|75|SRF ? PD : SD|
|arb_src7_vld|out|1|SRF ? PV : SV|
|arb_src7_rdy|in|1|output ready|

Regs: PV (rst 0), PD (75 b, no reset), PR pipe-ready (rst 1), SV (rst 0), SRF (rst 1), SD (75 b, no reset).

Comb:
|signal|formula|
|-|-|
|bc|PR \| !PV|
|catch|PV & SRF & !arb_src7_rdy|
|sready|SV ? arb_src7_rdy : !catch|

Next state:
|reg|next|
|-|-|
|PV|bc ? bpt2arb_req7_valid : 1|
|PD|(bc & valid) ? bpt2arb_req7_pd : PD|
|SV|SV ? !arb_src7_rdy : catch|
|SRF, PR|sready|
|SD|catch ? PD : SD (old PD)|

```python
class M:
    def reset(s): s.PV=s.SV=0; s.PR=s.SRF=1; s.PD=s.SD=0
    def step(s,i):  # outputs this cycle, then clock
        v,r=i['bpt2arb_req7_valid'],i['arb_src7_rdy']
        bc=int(s.PR or not s.PV)
        o={'bpt2arb_req7_ready':bc,'arb_src7_vld':s.PV if s.SRF else s.SV,
           'arb_src7_pd':s.PD if s.SRF else s.SD}
        c=int(s.PV and s.SRF and not r)
        sr=r if s.SV else 1-c
        s.SV=(1-r) if s.SV else c
        s.SRF=s.PR=sr
        if c: s.SD=s.PD
        if bc and v: s.PD=i['bpt2arb_req7_pd']
        s.PV=v if bc else 1
        return o
```
