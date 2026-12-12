# mqnic_l2_ingress
Parameters (values used): PFC_ENABLE=0, LFC_ENABLE=0, MAC_CTRL_ENABLE=0, AXIS_DATA_WIDTH=256, AXIS_KEEP_WIDTH=32, AXIS_USER_WIDTH=1, AXIS_USE_READY=0.

With these values the module is pure combinational pass-through (the MAC-control path exists only when (LFC_ENABLE or PFC_ENABLE) and MAC_CTRL_ENABLE, which is false). No registers; clk and rst unused.

| port | dir | width | meaning |
|-|-|-|-|
| clk | in | 1 | unused |
| rst | in | 1 | unused |
| s_axis_tdata | in | 256 | input data |
| s_axis_tkeep | in | 32 | input keep |
| s_axis_tvalid | in | 1 | input valid |
| s_axis_tready | out | 1 | input ready |
| s_axis_tlast | in | 1 | input last |
| s_axis_tuser | in | 1 | input user |
| m_axis_tdata | out | 256 | output data |
| m_axis_tkeep | out | 32 | output keep |
| m_axis_tvalid | out | 1 | output valid |
| m_axis_tready | in | 1 | output ready |
| m_axis_tlast | out | 1 | output last |
| m_axis_tuser | out | 1 | output user |
| rx_lfc_en | in | 1 | unused |
| rx_lfc_req | out | 1 | constant 0 |
| rx_lfc_ack | in | 1 | unused |
| rx_pfc_en | in | 8 | unused |
| rx_pfc_req | out | 8 | constant 0 |
| rx_pfc_ack | in | 8 | unused |
| rx_fc_quanta_step | in | 10 | unused |
| rx_fc_quanta_clk_en | in | 1 | unused |

| output | value |
|-|-|
| m_axis_tdata | s_axis_tdata |
| m_axis_tkeep | s_axis_tkeep |
| m_axis_tvalid | s_axis_tvalid |
| m_axis_tlast | s_axis_tlast |
| m_axis_tuser | s_axis_tuser |
| s_axis_tready | m_axis_tready |
| rx_lfc_req | 0 |
| rx_pfc_req | 0x00 |

```python
def f(i):
    return dict(m_axis_tdata=i['s_axis_tdata'], m_axis_tkeep=i['s_axis_tkeep'],
                m_axis_tvalid=i['s_axis_tvalid'], m_axis_tlast=i['s_axis_tlast'],
                m_axis_tuser=i['s_axis_tuser'], s_axis_tready=i['m_axis_tready'],
                rx_lfc_req=0, rx_pfc_req=0)
```
