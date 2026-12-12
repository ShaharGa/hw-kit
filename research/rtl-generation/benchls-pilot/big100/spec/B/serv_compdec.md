# serv_compdec — RV32C decompressor
No parameters.
| port | dir | w | meaning |
|-|-|-|-|
| i_clk | in | 1 | posedge |
| i_instr | in | 32 | instruction |
| i_ack | in | 1 | update o_iscomp |
| o_instr | out | 32 | ill ? i_instr : expanded (comb) |
| o_iscomp | out | 1 | reg, no reset: if i_ack, o_iscomp = !ill |
ill = 1 iff i[1:0]==3, or (i[1:0]==0 and i[15:14]==2). All other encodings are expanded as below (fields listed MSB→LSB, `v:w` = value of width w; `i[h:l]` = bits of i_instr; r' = {01, i[h:l]}). Opcodes: LOAD 03, OP_IMM 13, STORE 23, OP 33, LUI 37, BRANCH 63, JALR 67, JAL 6F.
| i[1:0] | select | expansion |
|-|-|-|
| 0 | [15:14]=0 | addi4spn |
| 0 | 1 | lw |
| 0 | 3 | sw |
| 1 | [15:13]=0 | addi |
| 1 | 1,5 | jal/j |
| 1 | 2 | li |
| 1 | 3 | lui; if i[11:7]==2 addi16sp |
| 1 | 4, [11:10]=0/1 | srli/srai |
| 1 | 4, 2 | andi |
| 1 | 4, 3, [6:5]=0..3 | sub/xor/or/and |
| 1 | 6,7 | beqz/bnez |
| 2 | [15:14]=0 | slli |
| 2 | 1 | lwsp |
| 2 | 2 | [12]=0: [6:2]≠0 mv else jr; [12]=1: [6:2]≠0 add, else [11:7]=0 ebreak (0x00100073) else jalr |
| 2 | 3 | swsp |
Exact bit layouts are given by the model:
```python
def exp(i):
 b=lambda h,l=None:(i>>(l if l is not None else h))&((1<<((h-(l if l is not None else h))+1))-1)
 def c(*f):
  r=0
  for v,w in f:r=r<<w|(v&((1<<w)-1))
  return r
 s=b(12);S=lambda n:(((1<<n)-1) if s else 0,n)
 q,f3,f2=b(1,0),b(15,13),b(15,14);rd=b(11,7);r2=b(6,2);p=(1,2)
 if q==3 or(q==0 and f2==2):return i,1
 if q==0:
  if f2==0:x=c((0,2),(b(10,7),4),(b(12,11),2),(b(5),1),(b(6),1),(0,2),(2,5),(0,3),p,(b(4,2),3),(0x13,7))
  elif f2==1:x=c((0,5),(b(5),1),(b(12,10),3),(b(6),1),(0,2),p,(b(9,7),3),(2,3),p,(b(4,2),3),(3,7))
  else:x=c((0,5),(b(5),1),(s,1),p,(b(4,2),3),p,(b(9,7),3),(2,3),(b(11,10),2),(b(6),1),(0,2),(0x23,7))
 elif q==1:
  if f3==0:x=c(S(6),(s,1),(r2,5),(rd,5),(0,3),(rd,5),(0x13,7))
  elif f3 in(1,5):x=c((s,1),(b(8),1),(b(10,9),2),(b(6),1),(b(7),1),(b(2),1),(b(11),1),(b(5,3),3),S(9),(0,4),(1-b(15),1),(0x6F,7))
  elif f3==2:x=c(S(6),(s,1),(r2,5),(0,5),(0,3),(rd,5),(0x13,7))
  elif f3==3:
   x=c(S(15),(r2,5),(rd,5),(0x37,7))
   if rd==2:x=c(S(3),(b(4,3),2),(b(5),1),(b(2),1),(b(6),1),(0,4),(2,5),(0,3),(2,5),(0x13,7))
  elif f3==4:
   k=b(11,10);R=(p,(b(9,7),3))
   if k<2:x=c((0,1),(b(10),1),(0,5),(r2,5),*R,(5,3),*R,(0x13,7))
   elif k==2:x=c(S(6),(s,1),(r2,5),*R,(7,3),*R,(0x13,7))
   else:x=c(((32,0,0,0)[b(6,5)],7),p,(b(4,2),3),*R,((0,4,6,7)[b(6,5)],3),*R,(0x33,7))
  else:x=c(S(4),(b(6,5),2),(b(2),1),(0,5),p,(b(9,7),3),(0,2),(b(13),1),(b(11,10),2),(b(4,3),2),(s,1),(0x63,7))
 else:
  if f2==0:x=c((0,7),(r2,5),(rd,5),(1,3),(rd,5),(0x13,7))
  elif f2==1:x=c((0,4),(b(3,2),2),(s,1),(b(6,4),3),(0,2),(2,5),(2,3),(rd,5),(3,7))
  elif f2==3:x=c((0,4),(b(8,7),2),(s,1),(r2,5),(2,5),(2,3),(b(11,9),3),(0,2),(0x23,7))
  elif not s:x=c((0,7),(r2,5),(0,5),(0,3),(rd,5),(0x33,7)) if r2 else c((0,12),(rd,5),(0,8),(0x67,7))
  elif r2:x=c((0,7),(r2,5),(rd,5),(0,3),(rd,5),(0x33,7))
  else:x=0x00100073 if rd==0 else c((0,12),(rd,5),(0,3),(1,5),(0x67,7))
 return x,0
class M:
 def reset(s):s.c=0  # no reset; power-up unknown
 def step(s,i):
  x,ill=exp(i['i_instr']);o=dict(o_instr=x,o_iscomp=s.c)
  if i['i_ack']:s.c=1-ill
  return o
```
