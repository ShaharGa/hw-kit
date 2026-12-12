# axis_register — AXI-Stream skid-buffer register
Parameters (values used): DATA_WIDTH=8, KEEP_ENABLE=0, KEEP_WIDTH=1, LAST_ENABLE=1, ID_ENABLE=0, ID_WIDTH=8, DEST_ENABLE=0, DEST_WIDTH=8, USER_ENABLE=1, USER_WIDTH=1, REG_TYPE=2 (skid buffer, no bubbles). Only the REG_TYPE=2 behaviour is required.

|port|dir|w|meaning|
|-|-|-|-|
|clk|in|1|posedge clock|
|rst|in|1|sync reset, active high|
|s_axis_tdata|in|8|input data|
|s_axis_tkeep|in|1|ignored (KEEP_ENABLE=0)|
|s_axis_tvalid|in|1|input valid|
|s_axis_tready|out|1|= register RDY|
|s_axis_tlast|in|1|input last|
|s_axis_tid|in|8|ignored|
|s_axis_tdest|in|8|ignored|
|s_axis_tuser|in|1|input user|
|m_axis_tdata|out|8|= M.data|
|m_axis_tkeep|out|1|constant 1|
|m_axis_tvalid|out|1|= MV|
|m_axis_tready|in|1|output ready|
|m_axis_tlast|out|1|= M.last|
|m_axis_tid|out|8|constant 0|
|m_axis_tdest|out|8|constant 0|
|m_axis_tuser|out|1|= M.user|

Registers (all power-up/initial value 0): RDY, MV, TV (temp valid) — cleared to 0 by rst; output payload M = {data(8), last, user} and temp payload T = {data, last, user} — NOT affected by rst (power-up 0).

Comb: early = m_tready \| (!TV & (!MV \| !s_tvalid)).

Control (evaluated from current regs/inputs):
|RDY|m_tready \| !MV|m_tready|MV next|TV next|payload action|
|-|-|-|-|-|-|
|1|1|x|s_tvalid|TV|M = input|
|1|0|x|MV|s_tvalid|T = input|
|0|x|1|TV|0|M = T|
|0|x|0|MV|TV|none|

RDY next = early. If rst: RDY, MV, TV = 0 (payload actions above still happen in that cycle per the table, using pre-reset values). "input" = {s_tdata, s_tlast, s_tuser}; payload is copied even when s_tvalid=0.

```python
class M:
    def reset(s): s.RDY=s.MV=s.TV=0; s.M=(0,0,0); s.T=(0,0,0)  # power-up
    def step(s,i):  # outputs this cycle, then clock
        mr,sv=i['m_axis_tready'],i['s_axis_tvalid']
        inp=(i['s_axis_tdata'],i['s_axis_tlast'],i['s_axis_tuser'])
        o=dict(s_axis_tready=s.RDY,m_axis_tdata=s.M[0],m_axis_tkeep=1,m_axis_tvalid=s.MV,
               m_axis_tlast=s.M[1],m_axis_tid=0,m_axis_tdest=0,m_axis_tuser=s.M[2])
        early=int(mr or (not s.TV and (not s.MV or not sv)))
        mv,tv=s.MV,s.TV
        if s.RDY:
            if mr or not s.MV: mv=sv; s.M=inp
            else: tv=sv; s.T=inp
        elif mr: mv=s.TV; tv=0; s.M=s.T
        if i['rst']: s.RDY=s.MV=s.TV=0
        else: s.RDY,s.MV,s.TV=early,mv,tv
        return o
```
