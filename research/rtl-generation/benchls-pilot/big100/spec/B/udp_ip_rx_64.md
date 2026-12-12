# udp_ip_rx_64 (UDP header extractor, 64-bit AXI stream)
No parameters. Clock clk rising edge; rst synchronous, active high. Every register powers up 0; rst clears only the registers marked "R".

## Ports
| port | dir | width | meaning |
|-|-|-|-|
| clk, rst | in | 1 | clock, sync reset |
| s_ip_hdr_valid | in | 1 | IP header valid |
| s_ip_hdr_ready | out | 1 | = reg hr |
| s_eth_dest_mac, s_eth_src_mac | in | 48 | |
| s_eth_type | in | 16 | |
| s_ip_version, s_ip_ihl | in | 4 | |
| s_ip_dscp | in | 6 | |
| s_ip_ecn | in | 2 | |
| s_ip_length, s_ip_identification | in | 16 | |
| s_ip_flags | in | 3 | |
| s_ip_fragment_offset | in | 13 | |
| s_ip_ttl, s_ip_protocol | in | 8 | |
| s_ip_header_checksum | in | 16 | |
| s_ip_source_ip, s_ip_dest_ip | in | 32 | |
| s_ip_payload_axis_tdata | in | 64 | D |
| s_ip_payload_axis_tkeep | in | 8 | K |
| s_ip_payload_axis_tvalid | in | 1 | V |
| s_ip_payload_axis_tready | out | 1 | = reg pr |
| s_ip_payload_axis_tlast | in | 1 | LAST |
| s_ip_payload_axis_tuser | in | 1 | USER |
| m_udp_hdr_valid | out | 1 | = reg hv |
| m_udp_hdr_ready | in | 1 | |
| m_eth_dest_mac ... m_ip_dest_ip (16 outputs) | out | same as s_ counterpart | header regs |
| m_udp_source_port, m_udp_dest_port, m_udp_length, m_udp_checksum | out | 16 | UDP regs |
| m_udp_payload_axis_tdata | out | 64 | = od |
| m_udp_payload_axis_tkeep | out | 8 | = ok |
| m_udp_payload_axis_tvalid | out | 1 | = ov |
| m_udp_payload_axis_tready | in | 1 | MR |
| m_udp_payload_axis_tlast | out | 1 | = ol |
| m_udp_payload_axis_tuser | out | 1 | = ou |
| busy | out | 1 | = reg busy |
| error_header_early_termination | out | 1 | = reg ehe |
| error_payload_early_termination | out | 1 | = reg epe |

## Registers
| reg | width | R | next |
|-|-|-|-|
| st | 3 | R→0 | ns |
| hr, pr, ehe, epe | 1 | R→0 | hr_n, pr_n, ehe_n, epe_n |
| hv | 1 | R→0 | hv_n |
| busy | 1 | R→0 | ns != 0 |
| wc | 16 | no | wc_n |
| 16 m_eth/m_ip regs | - | no | if store_hdr: copy s_ counterparts |
| sp,dp,len,cs | 16 | no | if store_w0: sp={D[7:0],D[15:8]}, dp={D[23:16],D[31:24]}, len={D[39:32],D[47:40]}, cs={D[55:48],D[63:56]} |
| lwd(64), lwk(8) | - | no | if store_last: lwd<=td_i, lwk<=tk_i |
| ov, tv(temp valid), ir | 1 | R→0 | output stage |
| od,ok,ol,ou / temp td,tk,tl,tu | - | no | output stage |

## Main FSM (combinational, pre-edge values)
hs = pr AND V. early = MR OR (NOT tv AND NOT ov).
Defaults: ns=0, hr_n=0, pr_n=0, store_*=0, wc_n=wc, hv_n = hv AND NOT m_udp_hdr_ready, ehe_n=epe_n=0, internal stream td_i=tk_i=tv_i=tl_i=tu_i=0. "done" means: pr_n=0, hr_n = NOT hv_n, ns=0.

| st | condition | actions |
|-|-|-|
| 0 IDLE | hr AND s_ip_hdr_valid | hr_n=0, pr_n=1, store_hdr=1, ns=1 |
| 0 | else | hr_n = NOT hv_n, ns=0 |
| 1 HDR | always | pr_n=1, wc_n = {D[39:32],D[47:40]} − 8 (mod 2^16), ns=1 |
| 1 | hs AND NOT LAST | store_w0=1, hv_n=1, pr_n=early, ns=2 |
| 1 | hs AND LAST | store_w0=1, ehe_n=1, hv_n=0, hr_n=1, pr_n=0, ns=0 |
| 2 PAY | always | pr_n=early, td_i=D, tk_i=K, tl_i=LAST, tu_i=USER, store_last=1, ns=2 |
| 2 | hs | wc_n=wc−8 (mod 2^16), tv_i=1 |
| 2 | hs, wc≤8 | tk_i = K AND mask(wc) where mask(n) = low n bits set |
| 2 | hs, wc≤8, LAST | if tc(K) < wc[4:0]: epe_n=1, tu_i=1. done |
| 2 | hs, wc≤8, NOT LAST | tv_i=0, ns=3 |
| 2 | hs, wc>8, LAST | epe_n=1, tu_i=1, done |
| 3 LAST | always | pr_n=early, td_i=lwd, tk_i=lwk, tl_i=LAST, tu_i=USER, ns=3 |
| 3 | hs AND LAST | tv_i=1, done |
| 4 WAIT | always | pr_n=1, ns=4; hs AND LAST → done (state never reached) |
| 5-7 | - | defaults (ns=0) |

tc(K) = number of trailing 1 bits of K (0..8); compared as unsigned.
Note: in st=2/3/4 "done" uses hv_n which is the default hv AND NOT m_udp_hdr_ready; in st=1 hv_n was set to 0 first, so hr_n=1.
store_hdr / store_w0 / store_last / wc update happen even when rst=1.

## Output skid stage
| condition (priority) | ov_n | tv_n | data action |
|-|-|-|-|
| ir AND (MR OR NOT ov) | tv_i | tv | od..ou <= td_i..tu_i |
| ir (else) | ov | tv_i | temp <= td_i..tu_i |
| NOT ir AND MR | tv | 0 | od..ou <= temp |
| else | ov | tv | hold |
ir_n = early. rst: ov=tv=ir=0 (data updates still occur).

## Reference model
```python
H=['eth_dest_mac','eth_src_mac','eth_type','ip_version','ip_ihl','ip_dscp','ip_ecn','ip_length','ip_identification','ip_flags','ip_fragment_offset','ip_ttl','ip_protocol','ip_header_checksum','ip_source_ip','ip_dest_ip']
def tc(k):
  n=0
  while n<8 and k>>n&1:n+=1
  return n
sw=lambda d,b:(d>>b&255)<<8|d>>(b+8)&255
class M:
 def reset(s):
  for r in 'st hr pr hv busy ehe epe wc sp dp ln cs lwd lwk ov tv ir od ok ol ou td tk tl tu'.split():setattr(s,r,0)
  s.h={k:0 for k in H}
 def step(s,i):
  g=lambda n:i['s_ip_payload_axis_'+n];D,K,V,L,U=g('tdata'),g('tkeep'),g('tvalid'),g('tlast'),g('tuser')
  MR=i['m_udp_payload_axis_tready'];st=s.st;hs=s.pr and V
  early=int(MR or (not s.tv and not s.ov))
  hv=int(s.hv and not i['m_udp_hdr_ready']);hr=pr=0;sh=w0=sl=0;wc=s.wc;ehe=epe=0
  td=tk=tv=tl=tu=0;ns=0
  def done():return 0,int(not hv),0
  if st==0:
   hr=int(not hv)
   if s.hr and i['s_ip_hdr_valid']:hr,pr,sh,ns=0,1,1,1
  elif st==1:
   pr,ns=1,1;wc=(sw(D,32)-8)&0xFFFF
   if hs:
    w0,hv,pr,ns=1,1,early,2
    if L:ehe,hv,hr,pr,ns=1,0,1,0,0
  elif st==2:
   pr,td,tk,tl,tu,sl,ns=early,D,K,L,U,1,2
   if hs:
    wc=(s.wc-8)&0xFFFF;tv=1
    if s.wc<=8:
     tk=K&((1<<s.wc)-1)
     if L:
      if tc(K)<(s.wc&31):epe=tu=1
      pr,hr,ns=done()
     else:tv,ns=0,3
    elif L:epe=tu=1;pr,hr,ns=done()
  elif st==3:
   pr,td,tk,tl,tu,ns=early,s.lwd,s.lwk,L,U,3
   if hs and L:tv=1;pr,hr,ns=done()
  elif st==4:
   pr,ns=1,4
   if hs and L:pr,hr,ns=done()
  # output stage
  ov,tvv=s.ov,s.tv
  if s.ir:
   if MR or not s.ov:ov=tv;s.od,s.ok,s.ol,s.ou=td,tk,tl,tu
   else:tvv=tv;s.td,s.tk,s.tl,s.tu=td,tk,tl,tu
  elif MR:ov,tvv=s.tv,0;s.od,s.ok,s.ol,s.ou=s.td,s.tk,s.tl,s.tu
  s.wc=wc
  if sh:s.h={k:i['s_'+k] for k in H}
  if sl:s.lwd,s.lwk=td,tk
  if w0:s.sp,s.dp,s.ln,s.cs=sw(D,0),sw(D,16),sw(D,32),sw(D,48)
  if i['rst']:s.st=s.hr=s.pr=s.hv=s.busy=s.ehe=s.epe=s.ov=s.ir=s.tv=0
  else:
   s.st,s.hr,s.pr,s.hv,s.ehe,s.epe,s.busy=ns,hr,pr,hv,ehe,epe,int(ns!=0)
   s.ov,s.ir,s.tv=ov,early,tvv
  o={'m_'+k:v for k,v in s.h.items()}
  o.update(s_ip_hdr_ready=s.hr,s_ip_payload_axis_tready=s.pr,m_udp_hdr_valid=s.hv,m_udp_source_port=s.sp,m_udp_dest_port=s.dp,m_udp_length=s.ln,m_udp_checksum=s.cs,m_udp_payload_axis_tdata=s.od,m_udp_payload_axis_tkeep=s.ok,m_udp_payload_axis_tvalid=s.ov,m_udp_payload_axis_tlast=s.ol,m_udp_payload_axis_tuser=s.ou,busy=s.busy,error_header_early_termination=s.ehe,error_payload_early_termination=s.epe)
  return o
```
