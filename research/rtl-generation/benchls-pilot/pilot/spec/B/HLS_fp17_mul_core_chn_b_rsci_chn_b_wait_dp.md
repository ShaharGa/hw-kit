# HLS_fp17_mul_core_chn_b_rsci_chn_b_wait_dp
|port|dir|width|meaning|
|-|-|-|-|
|nvdla_core_clk|in|1|clock, rising edge|
|nvdla_core_rstn|in|1|async reset, active low|
|chn_b_rsci_oswt|in|1|output-wait strobe|
|chn_b_rsci_biwt|in|1|input valid this cycle|
|chn_b_rsci_bdwt|in|1|buffer consumed|
|chn_b_rsci_d|in|17|data in|
|chn_b_rsci_bawt|out|1|data available|
|chn_b_rsci_wen_comp|out|1|enable|
|chn_b_rsci_d_mxwt|out|17|selected data|
Registers (reset 0 when rstn=0, async):
|reg|width|next|
|-|-|-|
|bcwt|1|(bcwt \| biwt) & ~bdwt|
|d_bfwt|17|d_mxwt|
Combinational:
|output|formula|
|-|-|
|bawt|biwt \| bcwt|
|wen_comp|~oswt \| bawt|
|d_mxwt|bcwt=0: d; bcwt=1: d_bfwt|
```python
class M:
    def reset(s): s.bcwt = 0; s.bf = 0
    def step(s, oswt, biwt, bdwt, d):
        bawt = biwt | s.bcwt
        mx = s.bf if s.bcwt else d
        out = dict(bawt=bawt, wen_comp=(1 - oswt) | bawt, d_mxwt=mx)
        s.bcwt = (s.bcwt | biwt) & (1 - bdwt); s.bf = mx
        return out
```
Outputs are combinational from current inputs and pre-edge register values.
