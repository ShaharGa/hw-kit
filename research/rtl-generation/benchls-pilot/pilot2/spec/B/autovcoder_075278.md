# autovcoder_075278
No parameters. Clock: rising clk_i. Reset: rst_i sync, active high.
| name | dir | width | meaning |
|---|---|---|---|
| clk_i | in | 1 | clock |
| rst_i | in | 1 | sync reset |
| stall_d, kill_x | in | 1 | unused |
| operand_0_d, operand_1_d | in | 32 | unused |
| result_x | out | 32 | reg R |
| stall_request_x | out | 1 | S != 0 |
| reg | width | reset | otherwise |
|---|---|---|---|
| R | 32 | 0 | hold |
| S | 3 | 0 | hold |
```python
class M:
    def reset(s): s.R=s.S=0
    def step(s,i):
        if i['rst_i']: s.reset()
        return {'result_x':s.R,'stall_request_x':int(s.S!=0)}
```
