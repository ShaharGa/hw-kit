# CDMA_mgc_shift_l (combinational)
Parameters: width_a=4, signd_a=1, width_s=2, width_z=8.
| port | dir | w | meaning |
|-|-|-|-|
| a | in | 4 | signed (two's complement) value |
| s | in | 2 | unsigned left-shift amount 0..3 |
| z | out | 8 | result |
z = (sign-extend a to 8 bits) << s, truncated to 8 bits. Bits shifted in at the bottom are 0; bits above bit 3 of a are copies of a[3].
| s | z |
|-|-|
| 0 | {a3,a3,a3,a3,a3:a0} |
| 1 | {a3,a3,a3,a3:a0,0} |
| 2 | {a3,a3,a3:a0,0,0} |
| 3 | {a3,a3:a0,0,0,0} |
```python
def f(a, s):
    x = a | (0xF0 if a & 8 else 0)
    return (x << s) & 0xFF
```
