# SDP_X_X_relu_core_chn_relu_in_rsci_chn_relu_in_wait_ctrl
All ports 1 bit. Prefix chn_relu_in_rsci_ abbreviated `r_`.
|port|dir|meaning|
|-|-|-|
|nvdla_core_clk|in|clock, rising edge|
|nvdla_core_rstn|in|async reset, active low|
|r_oswt|in|output strobe|
|core_wen|in|core enable|
|r_iswt0|in|input strobe|
|r_ld_core_psct|in|load request|
|core_wten|in|core wait enable|
|r_vd|in|valid|
|r_biwt|out|input taken|
|r_bdwt|out|done|
|r_ld_core_sct|out|load|
Internal: pdswt0 = ~core_wten & iswt0; ogwt = pdswt0 \| icwt.
|output|formula|
|-|-|
|biwt|ogwt & vd|
|bdwt|oswt & core_wen|
|ld_core_sct|ld_core_psct & ogwt|
Register icwt (1 bit, reset 0, async): next = (icwt \| pdswt0) & ~biwt.
```python
class M:
    def reset(s): s.icwt = 0
    def step(s, oswt, core_wen, iswt0, psct, core_wten, vd):
        pd = (1 - core_wten) & iswt0
        og = pd | s.icwt
        bi = og & vd
        s.icwt = (s.icwt | pd) & (1 - bi)
        return dict(biwt=bi, bdwt=oswt & core_wen, ld_core_sct=psct & og)
```
Outputs are combinational from current inputs and pre-edge icwt.
