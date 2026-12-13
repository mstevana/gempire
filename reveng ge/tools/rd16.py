"""Recursive-descent 16-bit disassembler for unpacked Turbo C MZ (large model).
Follows far/near calls, jumps and Turbo C switch jump tables, so code after inline jump tables stays
in sync (the linear asm/*.asm listings desync after tables).  Function entries get a blank line.
usage: python rd16.py exe/EMPIRE.EXE asm/EMPIRE.rd.asm"""
import re,struct,sys,collections
from capstone import *
from capstone.x86 import *
def load(path):
    f=open(path,'rb').read()
    hdr=struct.unpack_from('<H',f,8)[0]; nrel=struct.unpack_from('<H',f,6)[0]; relo=struct.unpack_from('<H',f,0x18)[0]
    img=f[hdr*16:]
    rel=[struct.unpack_from('<HH',f,relo+i*4) for i in range(nrel)]
    return img,rel
img,rel=load(sys.argv[1])
ds=struct.unpack_from('<H',img,1)[0]
segs=set([0]); relpos=[]
for off,seg in rel:
    p=seg*16+off; v=struct.unpack_from('<H',img,p)[0]; relpos.append((p,v))
    if v<ds: segs.add(v)
segs=sorted(segs)+[ds]
segend={s:segs[i+1]*16 for i,s in enumerate(segs[:-1])}
def segof(lin):
    s=None
    for x in segs[:-1]:
        if x*16<=lin: s=x
    return s
data=img[ds*16:]
strs={}
for m in re.finditer(rb'[\x20-\x7e\x80-\xa5]{3,}\x00',data): strs[m.start()]=m.group()[:-1].decode('cp437')
md=Cs(CS_ARCH_X86,CS_MODE_16); md.detail=True
entries=set(); funcs=set()
# far call targets from raw bytes 9A oo oo ss ss where ss is a code seg (use reloc positions)
relset={p for p,v in relpos}
for p,v in relpos:
    if v<ds and p>=3 and img[p-3]==0x9a:
        o=struct.unpack_from('<H',img,p-2)[0]; entries.add((v,o)); funcs.add((v,o))
    # far pointer in data or code: off word before seg word
    elif v<ds and p>=2:
        o=struct.unpack_from('<H',img,p-2)[0]
        if v*16+o< segend.get(v,0) and img[p-3]!=0x9a:
            # candidate function pointer; only accept if starts with push bp (55) or common prologue
            if img[v*16+o]==0x55: entries.add((v,o)); funcs.add((v,o))
entries.add((0,0)); funcs.add((0,0))
insns={}  # (seg,off)->insn
work=list(entries); seen=set()
jt_notes={}
while work:
    s,o=work.pop()
    base=s*16; end=segend[s]
    while True:
        if (s,o) in seen or base+o>=end: break
        seen.add((s,o))
        code=img[base+o:min(end,base+o+16)]
        try: ins=next(md.disasm(code,o))
        except StopIteration: break
        insns[(s,o)]=ins
        mn=ins.mnemonic; nxt=o+ins.size
        if mn in('ret','retf','iret','hlt'): break
        if mn=='lcall' or mn=='ljmp':
            if ins.size==5:
                tg=struct.unpack_from('<HH',ins.bytes,1)
                if tg[1] in segend: work.append((tg[1],tg[0])); funcs.add((tg[1],tg[0]))
            if mn=='ljmp': break
            o=nxt; continue
        if mn=='call' or mn=='jmp' or mn.startswith('j') or mn.startswith('loop') or mn=='jcxz':
            op=ins.operands[0] if ins.operands else None
            if op is not None and op.type==X86_OP_IMM:
                t=op.imm & 0xffff; work.append((s,t))
                if mn=='call': funcs.add((s,t))
            elif mn=='jmp' and op is not None and op.type==X86_OP_MEM and op.mem.segment==X86_REG_CS and op.mem.base==X86_REG_BX:
                disp=op.mem.disp & 0xffff
                # find preceding cmp bx, N or mov cx,N
                n=None; tbase=disp
                for back in range(1,12):
                    pi=None
                    for k in range(1,6):
                        if (s,o-k) in insns and insns[(s,o-k)].address+insns[(s,o-k)].size==o: pi=insns[(s,o-k)];break
                    break
                # scan previous 40 bytes of decoded insns
                prev=[insns[(s,x)] for x in range(max(0,o-60),o) if (s,x) in insns]
                pairs=False; cnt=None; tb=None
                for p in reversed(prev):
                    if p.mnemonic=='cmp' and p.op_str.startswith('bx, ') and cnt is None:
                        try: cnt=int(p.op_str[4:],0)+1
                        except: pass
                    if p.mnemonic=='mov' and p.op_str.startswith('cx, ') and cnt is None:
                        try: cnt=int(p.op_str[4:],0); pairs=True
                        except: pass
                    if p.mnemonic=='mov' and p.op_str.startswith('bx, 0x') and pairs and tb is None:
                        tb=int(p.op_str[4:],16)
                if cnt and 0<cnt<200:
                    if pairs and tb is not None: tbase=tb+disp
                    tg=[]
                    for i in range(cnt):
                        t=struct.unpack_from('<H',img,base+tbase+2*i)[0]; tg.append(t); work.append((s,t))
                    jt_notes[(s,o)]=tg
                    # mark table bytes as data
                break
            if mn=='jmp': break
        o=nxt
out=open(sys.argv[2],'w',encoding='utf-8')
out.write('; DS = %04X recursive-descent listing\n'%ds)
for i,s in enumerate(segs[:-1]):
    out.write('\n;================ segment %04X (%d bytes)\n'%(s,segend[s]-s*16))
    o=0; end=segend[s]-s*16
    while o<end:
        if (s,o) in insns:
            ins=insns[(s,o)]
            note=''
            if ins.mnemonic=='lcall' and ins.size==5:
                oo,sg=struct.unpack_from('<HH',ins.bytes,1); note='  ; -> %04X:%04X'%(sg,oo)
            elif (s,o) in jt_notes: note='  ; jt: '+' '.join('%X'%t for t in jt_notes[(s,o)])
            else:
                for mm in re.finditer(r'0x([0-9a-f]+)',ins.op_str):
                    v=int(mm.group(1),16)
                    if v in strs and v>0x40 and ins.mnemonic in('mov','push') : note='  ; "%s"'%strs[v][:40]; break
            if (s,o) in funcs: out.write('\n')
            out.write('%04X:%04X  %-20s %s %s%s\n'%(s,o,ins.bytes.hex(),ins.mnemonic,ins.op_str,note))
            o+=ins.size
        else:
            st=o
            while o<end and (s,o) not in insns and o-st<16: o+=1
            out.write('%04X:%04X  %-20s db\n'%(s,st,img[s*16+st:s*16+o].hex()))
out.close()
print(len(insns),len(funcs))
