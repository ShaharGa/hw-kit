# lfsr
Purely combinational parallel LFSR (no clock, no reset). Parameters used (defaults): LFSR_WIDTH=31, LFSR_POLY=0x10000001 (31-bit), LFSR_CONFIG="FIBONACCI", LFSR_FEED_FORWARD=0, REVERSE=0, DATA_WIDTH=8, STYLE="AUTO" (style does not change function). Only this parameter set must be implemented.

## Ports
| name | dir | width | meaning |
|---|---|---|---|
| data_in | in | 8 | data bits shifted in, MSB (bit 7) first |
| state_in | in | 31 | current LFSR state |
| data_out | out | 8 | bits shifted out |
| state_out | out | 31 | state after 8 shifts |

## Function
One shift (Fibonacci, taps from poly bit 28; poly bit 0 is ignored): fb = s[30] XOR s[27] XOR d; s = (s << 1 mod 2^31) | fb; the produced fb enters data_out at bit 0 and earlier outputs move up. Data bits used in order d[7], d[6], ..., d[0]. 8 shifts are unrolled; result as explicit equations (s = state_in, d = data_in):

| output bit | equation |
|---|---|
| state_out[k], k=0..7 | d[k] ^ s[k+20] ^ s[k+23] |
| state_out[k], k=8..30 | s[k-8] |
| data_out[k], k=0..7 | d[k] ^ s[k+20] ^ s[k+23] |

i.e. state_out[0]=d0^s20^s23, [1]=d1^s21^s24, [2]=d2^s22^s25, [3]=d3^s23^s26, [4]=d4^s24^s27, [5]=d5^s25^s28, [6]=d6^s26^s29, [7]=d7^s27^s30; data_out == state_out[7:0].

## Python reference model
```python
def lfsr(data_in, state_in):
    s, out = state_in, 0
    for k in range(7, -1, -1):
        fb = ((s >> 30) ^ (s >> 27) ^ (data_in >> k)) & 1
        s = ((s << 1) | fb) & 0x7FFFFFFF
        out = ((out << 1) | fb) & 0xFF
    return {'data_out': out, 'state_out': s}
```
