# autovcoder_032479
Combinational hex to 7-segment decoder (active-low segments). No parameters, no clock.

| port | dir | width | meaning |
|-|-|-|-|
| DATA_IN | in | 4 | hex digit |
| SEG_OUT | out | 7 | segment bits [6:0]; 0 = segment lit |

Segment map: bit 0 top, 1 upper-right, 2 lower-right, 3 bottom, 4 lower-left, 5 upper-left, 6 middle.

| DATA_IN | SEG_OUT[6:0] | hex |
|-|-|-|
| 0 | 1000000 | 40 |
| 1 | 1111001 | 79 |
| 2 | 0100100 | 24 |
| 3 | 0110000 | 30 |
| 4 | 0011001 | 19 |
| 5 | 0010010 | 12 |
| 6 | 0000010 | 02 |
| 7 | 1111000 | 78 |
| 8 | 0000000 | 00 |
| 9 | 0010000 | 10 |
| A | 0001000 | 08 |
| B | 0000011 | 03 |
| C | 1000110 | 46 |
| D | 0100001 | 21 |
| E | 0000110 | 06 |
| F | 0001110 | 0E |

Note: digit 6 has segment 0 (top) lit and digit 9 has segment 3 (bottom) lit; digit 7 has segment 5 off.

```python
T=[0x40,0x79,0x24,0x30,0x19,0x12,0x02,0x78,0x00,0x10,0x08,0x03,0x46,0x21,0x06,0x0E]
def f(DATA_IN): return T[DATA_IN & 15]
```
