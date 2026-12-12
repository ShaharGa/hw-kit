# udp_ip_tx_64 — UDP header + 64-bit payload stream to IP frame
No parameters. Clock: rising edge `clk`. Reset: `rst` active-HIGH, **synchronous**, applies only to registers marked "rst->0". Every register has power-on (initial) value 0.

## Ports
| name | dir | width | meaning |
|---|---|---|---|
| clk, rst | in | 1 | clock, sync reset |
| s_udp_hdr_valid | in | 1 | header valid |
| s_udp_hdr_ready | out | 1 | header ready (reg) |
| s_eth_dest_mac, s_eth_src_mac | in | 48 | |
| s_eth_type | in | 16 | |
| s_ip_version, s_ip_ihl | in | 4 | |
| s_ip_dscp | in | 6 | |
| s_ip_ecn | in | 2 | |
| s_ip_identification | in | 16 | |
| s_ip_flags | in | 3 | |
| s_ip_fragment_offset | in | 13 | |
| s_ip_ttl, s_ip_protocol | in | 8 | |
| s_ip_header_checksum | in | 16 | |
| s_ip_source_ip, s_ip_dest_ip | in | 32 | |
| s_udp_source_port, s_udp_dest_port, s_udp_length, s_udp_checksum | in | 16 | |
| s_udp_payload_axis_tdata | in | 64 | payload in |
| s_udp_payload_axis_tkeep | in | 8 | |
| s_udp_payload_axis_tvalid, _tlast, _tuser | in | 1 | |
| s_udp_payload_axis_tready | out | 1 | reg |
| m_ip_hdr_valid | out | 1 | reg |
| m_ip_hdr_ready | in | 1 | |
| m_eth_dest_mac, m_eth_src_mac (48), m_eth_type (16), m_ip_version (4), m_ip_ihl (4), m_ip_dscp (6), m_ip_ecn (2), m_ip_length (16), m_ip_identification (16), m_ip_flags (3), m_ip_fragment_offset (13), m_ip_ttl (8), m_ip_protocol (8), m_ip_header_checksum (16), m_ip_source_ip (32), m_ip_dest_ip (32) | out | as listed | stored header regs |
| m_ip_payload_axis_tdata | out | 64 | |
| m_ip_payload_axis_tkeep | out | 8 | |
| m_ip_payload_axis_tvalid, _tlast, _tuser | out | 1 | |
| m_ip_payload_axis_tready | in | 1 | |
| busy | out | 1 | reg |
| error_payload_early_termination | out | 1 | reg (1-cycle pulse) |

## Registers
| reg | width | reset | update |
|---|---|---|---|
| state | 3 | rst->0 (IDLE) | state_n |
| hdr_ready (s_udp_hdr_ready) | 1 | rst->0 | hdr_ready_n |
| pl_ready (s_udp_payload_axis_tready) | 1 | rst->0 | pl_ready_n |
| hv (m_ip_hdr_valid) | 1 | rst->0 | hv_n |
| busy | 1 | rst->0 | state_n != IDLE |
| err | 1 | rst->0 | err_n |
| wc (word count) | 16 | none | wc_n (updates even during rst) |
| header out regs, sport, dport, ulen, ucsum | | none | when store_hdr: copy inputs; m_ip_length <= (s_udp_length+20) mod 2^16 |
| lw_data, lw_keep | 64, 8 | none | when store_last: <= int data, int keep (final values of step below) |
| rdy_int | 1 | rst->0 | tready_early |
| out_v / tmp_v | 1 | rst->0 | skid buffer |
| out_d,out_k,out_l,out_u / tmp_* | 64,8,1,1 | none | skid buffer |

States: IDLE=0, WRITE_HEADER=1, WRITE_PAYLOAD=2, WRITE_PAYLOAD_LAST=3, WAIT_LAST=4 (unreachable; behaves as listed). Codes 5..7 behave like "defaults only" (next=IDLE).

## Combinational next-state (all on pre-edge values)
Defaults: state_n=IDLE, hdr_ready_n=0, pl_ready_n=0, store_hdr=0, store_last=0, wc_n=wc, hv_n=hv & !m_ip_hdr_ready, err_n=0, int (v,d,k,l,u)=0.
early = m_ip_payload_axis_tready | (!tmp_v & !out_v).
HW(sp,dp,ln,cs) = 64-bit word with bytes (byte j = bits 8j+7:8j): b0=sp[15:8], b1=sp[7:0], b2=dp[15:8], b3=dp[7:0], b4=ln[15:8], b5=ln[7:0], b6=cs[15:8], b7=cs[7:0]. "endpkt" means: pl_ready_n=0, hdr_ready_n=!hv_n, state_n=IDLE.
kc(keep) = number of consecutive 1 bits starting at bit 0 (0..8). ck(n) = (1<<n)-1 for n=0..8.

| state | condition | actions |
|---|---|---|
| IDLE | always | hdr_ready_n=!hv_n; wc_n=s_udp_length-8 (mod 2^16) |
| IDLE | hdr_ready & s_udp_hdr_valid & !rdy_int | store_hdr=1; hdr_ready_n=0; hv_n=1; state_n=WRITE_HEADER |
| IDLE | hdr_ready & s_udp_hdr_valid & rdy_int | as above but state_n=WRITE_PAYLOAD; v=1, d=HW(s_udp_source_port,s_udp_dest_port,s_udp_length,s_udp_checksum), k=0xFF; pl_ready_n=early |
| IDLE | else | state_n=IDLE |
| WRITE_HEADER | rdy_int | v=1, d=HW(sport,dport,ulen,ucsum), k=0xFF, pl_ready_n=early, state_n=WRITE_PAYLOAD |
| WRITE_HEADER | !rdy_int | state_n=WRITE_HEADER |
| WRITE_PAYLOAD | always first | pl_ready_n=early; d=s tdata, k=s tkeep, l=s tlast, u=s tuser; store_last=1; state_n=WRITE_PAYLOAD |
| WRITE_PAYLOAD | X = rdy_int & s tvalid | wc_n=wc-8; v=1 |
| | X & wc<=8 & tlast | k=ck(wc); if kc(s tkeep) < wc[4:0]: err_n=1, u=1; endpkt |
| | X & wc<=8 & !tlast | k=ck(wc); v=0; state_n=WRITE_PAYLOAD_LAST |
| | X & wc>8 & tlast | err_n=1, u=1; endpkt |
| | X & wc>8 & !tlast | state_n=WRITE_PAYLOAD |
| WRITE_PAYLOAD_LAST | always first | pl_ready_n=early; d=lw_data, k=lw_keep, l=s tlast, u=s tuser; state_n=WRITE_PAYLOAD_LAST |
| | pl_ready & s tvalid & tlast | v=1; endpkt |
| WAIT_LAST | always | pl_ready_n=1; state_n=WAIT_LAST |
| | s tvalid & tlast | endpkt |
Note: store_last captures the final k (i.e. ck(wc) when wc<=8). wc<=8 is unsigned 16-bit compare.

## Output skid buffer
| condition (priority) | action |
|---|---|
| rdy_int & (m tready \| !out_v) | out_v<=v; out_d,k,l,u <= int d,k,l,u |
| rdy_int (else) | tmp_v<=v; tmp_d,k,l,u <= int |
| !rdy_int & m tready | out_v<=tmp_v; out_*<=tmp_*; tmp_v<=0 |
rdy_int <= early. Outputs m_ip_payload_axis_* = out_* regs. rst then forces out_v, tmp_v, rdy_int to 0.

## Python model
```python
H=['eth_dest_mac','eth_src_mac','eth_type','ip_version','ip_ihl','ip_dscp','ip_ecn',
 'ip_identification','ip_flags','ip_fragment_offset','ip_ttl','ip_protocol',
 'ip_header_checksum','ip_source_ip','ip_dest_ip']
def HW(a,b,c,d):
  w=0
  for j,v in enumerate([a>>8,a,b>>8,b,c>>8,c,d>>8,d]): w|=(v&255)<<(8*j)
  return w
def kc(k):
  n=0
  while n<8 and (k>>n)&1: n+=1
  return n
class M:
  def __init__(s):
    s.r={k:0 for k in 'st hr pr hv busy err wc sp dp ul uc lwd lwk ri ov od ok ol ou tv td tk tl tu'.split()}
    s.h={k:0 for k in H+['ip_length']}
  def reset(s):
    for k in 'st hr pr hv busy err ri ov tv'.split(): s.r[k]=0
  def step(s,i):
    o=s.r; r=dict(o); g=lambda k:i['s_udp_payload_axis_'+k]
    mt=i['m_ip_payload_axis_tready']; early=int(mt or (not o['tv'] and not o['ov']))
    st=o['st']; sn=0; hrn=0; prn=0; sh=0; sl=0; wcn=o['wc']
    hvn=o['hv']&(1-i['m_ip_hdr_ready']); en=0; v=d=k=l=u=0
    def endp():
      nonlocal prn,hrn,sn; prn=0; hrn=int(not hvn); sn=0
    if st==0:
      hrn=int(not hvn); wcn=(i['s_udp_length']-8)&0xFFFF
      if o['hr'] and i['s_udp_hdr_valid']:
        sh=1; hrn=0; hvn=1; sn=1
        if o['ri']:
          v=1; k=255; prn=early; sn=2
          d=HW(i['s_udp_source_port'],i['s_udp_dest_port'],i['s_udp_length'],i['s_udp_checksum'])
    elif st==1:
      sn=1
      if o['ri']: v=1; k=255; prn=early; sn=2; d=HW(o['sp'],o['dp'],o['ul'],o['uc'])
    elif st==2:
      prn=early; d,k,l,u=g('tdata'),g('tkeep'),g('tlast'),g('tuser'); sl=1; sn=2
      if o['ri'] and g('tvalid'):
        wcn=(o['wc']-8)&0xFFFF; v=1; w=o['wc']
        if w<=8:
          k=(1<<w)-1
          if l:
            if kc(g('tkeep'))<(w&31): en=1; u=1
            endp()
          else: v=0; sn=3
        elif l: en=1; u=1; endp()
    elif st==3:
      prn=early; d,k,l,u=o['lwd'],o['lwk'],g('tlast'),g('tuser'); sn=3
      if o['pr'] and g('tvalid') and l: v=1; endp()
    elif st==4:
      prn=1; sn=4
      if g('tvalid') and g('tlast'): endp()
    r.update(st=sn,hr=hrn,pr=prn,hv=hvn,busy=int(sn!=0),err=en,wc=wcn,ri=early)
    if sh:
      for x in H: s.h[x]=i['s_'+x]
      s.h['ip_length']=(i['s_udp_length']+20)&0xFFFF
      r.update(sp=i['s_udp_source_port'],dp=i['s_udp_dest_port'],ul=i['s_udp_length'],uc=i['s_udp_checksum'])
    if sl: r.update(lwd=d,lwk=k)
    if o['ri']:
      if mt or not o['ov']: r.update(ov=v,od=d,ok=k,ol=l,ou=u)
      else: r.update(tv=v,td=d,tk=k,tl=l,tu=u)
    elif mt: r.update(ov=o['tv'],od=o['td'],ok=o['tk'],ol=o['tl'],ou=o['tu'],tv=0)
    s.r=r
    if i['rst']: s.reset()
    r=s.r; out={'m_'+x:s.h[x] for x in H}; out['m_ip_length']=s.h['ip_length']
    out.update(s_udp_hdr_ready=r['hr'],s_udp_payload_axis_tready=r['pr'],m_ip_hdr_valid=r['hv'],
      m_ip_payload_axis_tdata=r['od'],m_ip_payload_axis_tkeep=r['ok'],m_ip_payload_axis_tvalid=r['ov'],
      m_ip_payload_axis_tlast=r['ol'],m_ip_payload_axis_tuser=r['ou'],busy=r['busy'],
      error_payload_early_termination=r['err'])
    return out  # register values after the edge
```
