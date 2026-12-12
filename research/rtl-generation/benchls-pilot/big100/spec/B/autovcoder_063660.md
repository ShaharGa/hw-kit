# autovcoder_063660 — PCIe gen/lane valid-mask decoder (combinational)
Params (values used): GEN1_PIPEWIDTH=8, GEN2_PIPEWIDTH=16, GEN3_PIPEWIDTH=32, GEN4_PIPEWIDTH=8, GEN5_PIPEWIDTH=8. No clock, no state.

| port | dir | width | meaning |
|---|---|---|---|
| valid_pd | in | 1 | PHY data valid |
| gen | in | 3 | link generation (1..5) |
| linkup | in | 1 | link up |
| numberOfDetectedLanes | in | 5 | lane count, one-hot 1/2/4/8 expected |
| sel | out | 1 | 0 for gen 1 or 2, else 1 |
| valid | out | 64 | lane-byte valid mask |
| w | out | 1 | valid_pd & linkup |

## valid
valid = 0 when linkup=0. Otherwise valid = mask with the low N bits set (bits N-1..0 = 1, rest 0), mask = 0 if gen not in 1..5.
N = B(gen) * L(lanes):

| gen | B (=PIPEWIDTH/8) |
|---|---|
| 1 | 1 |
| 2 | 2 |
| 3 | 4 |
| 4 | 1 |
| 5 | 1 |
| 0,6,7 | mask = 0 |

| numberOfDetectedLanes | L |
|---|---|
| 5'b00001 | 1 |
| 5'b00010 | 2 |
| 5'b00100 | 4 |
| 5'b01000 | 8 |
| any other value | 16 |

Resulting N table:
| gen \ lanes | 1 | 2 | 4 | 8 | other |
|---|---|---|---|---|---|
| 1,4,5 | 1 | 2 | 4 | 8 | 16 |
| 2 | 2 | 4 | 8 | 16 | 32 |
| 3 | 4 | 8 | 16 | 32 | 64 (all ones) |

## sel truth table
| gen | sel |
|---|---|
| 1, 2 | 0 |
| 0, 3, 4, 5, 6, 7 | 1 |

## Python reference
```python
B={1:1,2:2,3:4,4:1,5:1}
LANES={1:1,2:2,4:4,8:8}
def f(valid_pd,gen,linkup,numberOfDetectedLanes):
    if gen in B:
        n=B[gen]*LANES.get(numberOfDetectedLanes,16)
        mask=(1<<n)-1
    else:
        mask=0
    return dict(sel=0 if gen in (1,2) else 1,
                valid=mask if linkup else 0,
                w=valid_pd&linkup)
```
