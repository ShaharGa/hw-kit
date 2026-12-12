# autovcoder_086108
|port|dir|width|meaning|
|-|-|-|-|
|CLOCK|in|1|clock, rising edge|
|RESET|in|1|sync reset, active high|
|PUSH_BUTTONS|in|4|b0 right, b1 down, b2 up, b3 left|
|STATE_OUT|out|2|= state register|
State reg 2 bits; RESET=1 at edge -> 0. Earlier row wins (priority).
|state|condition|next|
|-|-|-|
|0,3|b1|1|
|0,3|!b1 & b2|2|
|1,2|b0|0|
|1,2|!b0 & b3|3|
|any|else|hold|
```python
class M:
    def reset(s): s.st = 0
    def step(s, RESET, PB):
        out = s.st
        b = [(PB >> i) & 1 for i in range(4)]
        if RESET: s.st = 0
        elif s.st in (0, 3):
            s.st = 1 if b[1] else 2 if b[2] else s.st
        else:
            s.st = 0 if b[0] else 3 if b[3] else s.st
        return out
```
