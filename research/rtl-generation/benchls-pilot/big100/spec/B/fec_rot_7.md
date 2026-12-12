# fec_rot_7
Combinational, no params. Ports: c in 32 (input word); co out 32.

co[i] = XOR of the listed c bits:
| co | c bits | co | c bits |
|-|-|-|-|
|0|25|16|9,30|
|1|26|17|10,31|
|2|25,27|18|11|
|3|26,28|19|12|
|4|27,29|20|13|
|5|28,30|21|14,25|
|6|29,31|22|15,26|
|7|0,30|23|16,25,27|
|8|1,31|24|17,26,28|
|9|2|25|18,27,29|
|10|3|26|19,28,30|
|11|4,25|27|20,29,31|
|12|5,26|28|21,30|
|13|6,27|29|22,31|
|14|7,28|30|23|
|15|8,29|31|24|

```python
def f(c):
  b=lambda k:c>>k&1;t=lambda j:b(j+25) if 0<=j<7 else 0
  return sum((t(i)^t(i-2)^(b(i-7) if i>6 else 0)^t(i-11)^t(i-21)^t(i-23))<<i for i in range(32))
```
