# SDP_Y_INP_mgc_shift_r_v4 (combinational)
|port|dir|width|meaning|
|-|-|-|-|
|a|in|4|signed operand|
|s|in|2|shift amount, unsigned 0..3|
|z|out|8|result|
Function: t = a sign-extended to 8 bits (bits 7..4 = a[3]); z = t arithmetic-shift-right by s (vacated MSBs filled with a[3]).
|a[3]|z|
|-|-|
|0|a >> s (zero fill)|
|1|((0xF0\|a) >> s) \| (0xFF << (8-s) & 0xFF)|
```python
def z(a, s):
    t = a - 16 if a & 8 else a  # signed 4-bit
    return (t >> s) & 0xFF
```
