# arp_eth_tx — ARP frame fields to Ethernet header + 28-byte AXI-Stream payload
Parameters (values used): DATA_WIDTH=8, KEEP_ENABLE=0, KEEP_WIDTH=1. Derived: BYTE_LANES=1, HDR_SIZE=28, ptr width 5 bits.
Clock: rising edge `clk`. Reset: `rst` active-HIGH, **synchronous** (only control regs listed as "rst->0"; data regs not reset). All registers have power-on/initial value 0.

| port | dir | width | meaning |
|---|---|---|---|
| clk | in | 1 | clock |
| rst | in | 1 | sync reset, active high |
| s_frame_valid | in | 1 | input frame valid |
| s_frame_ready | out | 1 | input frame ready (register) |
| s_eth_dest_mac, s_eth_src_mac | in | 48 each | Ethernet MACs |
| s_eth_type | in | 16 | Ethertype |
| s_arp_htype, s_arp_ptype, s_arp_oper | in | 16 each | ARP fields |
| s_arp_sha, s_arp_tha | in | 48 each | sender / target MAC |
| s_arp_spa, s_arp_tpa | in | 32 each | sender / target IP |
| m_eth_hdr_valid | out | 1 | header valid (register) |
| m_eth_hdr_ready | in | 1 | header ready |
| m_eth_dest_mac, m_eth_src_mac | out | 48 each | stored MACs |
| m_eth_type | out | 16 | stored type |
| m_eth_payload_axis_tdata | out | 8 | payload byte |
| m_eth_payload_axis_tkeep | out | 1 | constant 1 |
| m_eth_payload_axis_tvalid | out | 1 | payload valid |
| m_eth_payload_axis_tready | in | 1 | payload ready |
| m_eth_payload_axis_tlast | out | 1 | last byte |
| m_eth_payload_axis_tuser | out | 1 | always 0 |
| busy | out | 1 | sending payload |

## Registers
| reg | width | rst | update |
|---|---|---|---|
| send (send_arp_header) | 1 | 0 | send_n |
| ptr | 5 | 0 | ptr_n |
| s_frame_ready | 1 | 0 | !hv_n & !send_n |
| m_eth_hdr_valid (hv) | 1 | 0 | hv_n |
| busy | 1 | 0 | send_n |
| rdy_int (internal ready) | 1 | 0 | tready | (!tmp_v & !out_v) (old values) |
| stored fields (dest, src, type, htype, ptype, oper, sha, spa, tha, tpa) | - | no reset | load inputs when store |
| out_v, out_d, out_l | 1,8,1 | out_v only:0 | output skid register (see below) |
| tmp_v, tmp_d, tmp_l | 1,8,1 | tmp_v only:0 | skid temp register |

## Control (combinational, in order; later assignment wins)
1. send_n=send, ptr_n=ptr, hv_n = hv & !m_eth_hdr_ready; int: v=0,d=0,l=0.
2. store = s_frame_ready & s_frame_valid. If store: hv_n=1, ptr_n=0, send_n=1.
3. If rdy_int & send: ptr_n=ptr+1 (5-bit), v=1, d=HDR[ptr] (0 if ptr>27); if ptr==27: l=1, send_n=0.
4. s_frame_ready_n = !hv_n & !send_n.

## Header byte table HDR[p] (fields big-endian, MSB first)
| p | byte |
|---|---|
| 0,1 | htype[15:8], htype[7:0] |
| 2,3 | ptype[15:8], ptype[7:0] |
| 4 | 0x06 |
| 5 | 0x04 |
| 6,7 | oper[15:8], oper[7:0] |
| 8..13 | sha[47:40] .. sha[7:0] |
| 14..17 | spa[31:24] .. spa[7:0] |
| 18..23 | tha[47:40] .. tha[7:0] |
| 24..27 | tpa[31:24] .. tpa[7:0] |

## Output skid buffer (uses int v,d,l from above)
| condition (priority order) | action |
|---|---|
| rdy_int & (tready or !out_v) | out_v<=v; out_d<=d; out_l<=l |
| rdy_int (else) | tmp_v<=v; tmp_d<=d; tmp_l<=l |
| !rdy_int & tready | out_v<=tmp_v; out_d<=tmp_d; out_l<=tmp_l; tmp_v<=0 |
| otherwise | hold |
Outputs: tdata=out_d, tvalid=out_v, tlast=out_l, tkeep=1, tuser=0. rst clears out_v, tmp_v, rdy_int (data/last regs keep values).

## Python model
```python
F=['htype','ptype','oper','sha','spa','tha','tpa']
class M:
  def __init__(s):
    s.r=dict(send=0,ptr=0,fr=0,hv=0,busy=0,ri=0,ov=0,od=0,ol=0,tv=0,td=0,tl=0)
    s.f={k:0 for k in F+['dest','src','type']}
  def reset(s):
    for k in 'send ptr fr hv busy ri ov tv'.split(): s.r[k]=0
  def hdr(s,p):
    f=s.f; b=[f['htype']>>8,f['htype'],f['ptype']>>8,f['ptype'],6,4,f['oper']>>8,f['oper']]
    b+=[f['sha']>>(8*k) for k in range(5,-1,-1)]+[f['spa']>>(8*k) for k in range(3,-1,-1)]
    b+=[f['tha']>>(8*k) for k in range(5,-1,-1)]+[f['tpa']>>(8*k) for k in range(3,-1,-1)]
    return b[p]&255 if p<28 else 0
  def step(s,i):
    r=dict(s.r); o=s.r; tr=i['m_eth_payload_axis_tready']
    send_n,ptr_n,hv_n=o['send'],o['ptr'],o['hv']&(1-i['m_eth_hdr_ready'])
    v=d=l=0; store=o['fr']&i['s_frame_valid']
    if store: hv_n,ptr_n,send_n=1,0,1
    if o['ri'] and o['send']:
      ptr_n=(o['ptr']+1)&31; v=1; d=s.hdr(o['ptr'])
      if o['ptr']==27: l=1; send_n=0
    r.update(send=send_n,ptr=ptr_n,hv=hv_n,busy=send_n,fr=int(not hv_n and not send_n))
    r['ri']=int(tr or (not o['tv'] and not o['ov']))
    if o['ri']:
      if tr or not o['ov']: r.update(ov=v,od=d,ol=l)
      else: r.update(tv=v,td=d,tl=l)
    elif tr: r.update(ov=o['tv'],od=o['td'],ol=o['tl'],tv=0)
    if store:
      for k in F: s.f[k]=i['s_arp_'+k]
      s.f['dest'],s.f['src'],s.f['type']=i['s_eth_dest_mac'],i['s_eth_src_mac'],i['s_eth_type']
    s.r=r
    if i['rst']: s.reset()
    r=s.r; f=s.f
    return dict(s_frame_ready=r['fr'],m_eth_hdr_valid=r['hv'],m_eth_dest_mac=f['dest'],
      m_eth_src_mac=f['src'],m_eth_type=f['type'],m_eth_payload_axis_tdata=r['od'],
      m_eth_payload_axis_tkeep=1,m_eth_payload_axis_tvalid=r['ov'],
      m_eth_payload_axis_tlast=r['ol'],m_eth_payload_axis_tuser=0,busy=r['busy'])
```
(step returns register outputs after the edge.)
