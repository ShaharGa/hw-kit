# prio_encode (combinational)
| port | dir | width | meaning |
|-|-|-|-|
| reqs | in | 6 | request vector |
| out | out | 3 | 1 + index of lowest set bit; 0 if none |

| reqs | out |
|-|-|
| 0 | 0 |
| bit0=1 | 1 |
| lowest set bit = 1 | 2 |
| lowest set bit = 2 | 3 |
| lowest set bit = 3 | 4 |
| lowest set bit = 4 | 5 |
| reqs = 32 (only bit 5) | 6 |

```python
def prio_encode(reqs):
    for k in range(6):
        if reqs>>k&1: return {'out':k+1}
    return {'out':0}
```
