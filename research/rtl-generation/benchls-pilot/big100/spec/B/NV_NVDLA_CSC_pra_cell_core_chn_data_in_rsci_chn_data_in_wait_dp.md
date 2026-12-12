# NV_NVDLA_CSC_pra_cell_core_chn_data_in_rsci_chn_data_in_wait_dp
No parameters.
| port | dir | width | meaning |
|-|-|-|-|
| nvdla_core_clk | in | 1 | clock, rising edge |
| nvdla_core_rstn | in | 1 | async reset, active low |
| chn_data_in_rsci_oswt | in | 1 | |
| chn_data_in_rsci_biwt | in | 1 | |
| chn_data_in_rsci_bdwt | in | 1 | |
| chn_data_in_rsci_d | in | 256 | input data |
| chn_data_in_rsci_bawt | out | 1 | |
| chn_data_in_rsci_wen_comp | out | 1 | |
| chn_data_in_rsci_d_mxwt | out | 256 | selected data |

Registers (reset 0): bcwt (1 bit), bfwt (256 bits).
Combinational:
| output | formula |
|-|-|
| bawt | biwt OR bcwt |
| wen_comp | (NOT oswt) OR bawt |
| d_mxwt | bcwt=0: d; bcwt=1: bfwt |

Each clk rising edge (when rstn=1): bcwt <= (bcwt OR biwt) AND NOT bdwt; bfwt <= d_mxwt (current value).

```python
class M:
  def reset(s):s.bc=0;s.bf=0
  def comb(s,oswt,biwt,d):
    ba=biwt|s.bc;return ba,(1-oswt)|ba,(s.bf if s.bc else d)
  def step(s,oswt,biwt,bdwt,d):
    o=s.comb(oswt,biwt,d);s.bc=(s.bc|biwt)&(1-bdwt);s.bf=o[2];return o
```
