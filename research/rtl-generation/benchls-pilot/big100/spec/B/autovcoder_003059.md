# autovcoder_003059 (AD7680 SPI read sequencer)
Parameters: ms_wait=99, ms_clk1_a=100, ms_clk11_a=140.
|port|dir|w|
|-|-|-|
|reset|in|1|
|dataclk|in|1|
|main_state|in|32|
|channel|in|6|
|ADC_DOUT|in|1|
|ADC_CS|out|1 (reg)|
|ADC_SCLK|out|1 (reg)|
|ADC_register|out|16 (reg)|

All registers posedge dataclk. Reset is SYNCHRONOUS, active high, and affects only ADC_CS=1, ADC_SCLK=1 (ADC_register holds during reset; no reset/initial value).

## Update when reset=0 (anything not listed holds)
|main_state|channel|ADC_CS|ADC_SCLK|ADC_register|
|-|-|-|-|-|
|99|any|1|1|hold|
|100|0|0|1|hold|
|100|1..24|0|0|hold|
|100|25..63|1|1|hold|
|140|4..19|hold|1|bit (19-channel) <= ADC_DOUT|
|140|other|hold|1|hold|
|other|any|hold|hold|hold|

```python
class M:
 def reset(s):s.cs=s.sclk=1;s.r=0  # r undefined at power-up
 def step(s,i):  # edge, then outputs
  ms,ch=i['main_state'],i['channel']
  if i['reset']:s.cs=s.sclk=1
  elif ms==99:s.cs=s.sclk=1
  elif ms==100:
   if ch==0:s.cs,s.sclk=0,1
   elif ch<=24:s.cs,s.sclk=0,0
   else:s.cs,s.sclk=1,1
  elif ms==140:
   s.sclk=1
   if 4<=ch<=19:b=19-ch;s.r=s.r&~(1<<b)|i['ADC_DOUT']<<b
  return{'ADC_CS':s.cs,'ADC_SCLK':s.sclk,'ADC_register':s.r}
```
