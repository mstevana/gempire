"""Disassemble an unpacked Turbo C MZ (from unlzexe) into per-segment listings.

Usage: python dis.py EMPIRE.EXE out.asm
Segments come from the relocation table; DS is taken from the startup 'mov dx, DGROUP'.
Immediate operands that land on a DS string are annotated with the string.
Far calls are annotated with their target as SSSS:OOOO.
"""
import re
import struct
import sys

from capstone import CS_ARCH_X86, CS_MODE_16, Cs


def load(path):
    f = open(path, 'rb').read()
    hdr_para = struct.unpack_from('<H', f, 8)[0]
    nrel = struct.unpack_from('<H', f, 6)[0]
    relo = struct.unpack_from('<H', f, 0x18)[0]
    img = f[hdr_para * 16:]
    rel = [struct.unpack_from('<HH', f, relo + i * 4) for i in range(nrel)]
    return img, rel


def main():
    img, rel = load(sys.argv[1])
    ds = struct.unpack_from('<H', img, 1)[0]  # startup: BA xx xx  mov dx, DGROUP
    segs = set([0])
    for off, seg in rel:
        v = struct.unpack_from('<H', img, seg * 16 + off)[0]
        if v < ds:
            segs.add(v)
    segs = sorted(segs) + [ds]

    # strings in DGROUP for annotation
    data = img[ds * 16:]
    strs = {}
    for m in re.finditer(rb'[\x20-\x7e\x80-\xa5]{3,}\x00', data):
        strs[m.start()] = m.group()[:-1].decode('cp437')

    md = Cs(CS_ARCH_X86, CS_MODE_16)
    md.skipdata = True
    out = open(sys.argv[2], 'w', encoding='utf-8')
    out.write('; DS = %04X  segments: %s\n' % (ds, ' '.join('%04X' % s for s in segs[:-1])))
    for i, s in enumerate(segs[:-1]):
        base, end = s * 16, segs[i + 1] * 16
        out.write('\n;================ segment %04X (%d bytes)\n' % (s, end - base))
        for ins in md.disasm(img[base:end], 0):
            note = ''
            if ins.mnemonic == 'lcall' and ins.size == 5:
                o, sg = struct.unpack_from('<HH', ins.bytes, 1)
                note = '  ; -> %04X:%04X' % (sg, o)
            else:
                for mm in re.finditer(r'0x([0-9a-f]+)', ins.op_str):
                    v = int(mm.group(1), 16)
                    if v in strs and v > 0x40:
                        note = '  ; "%s"' % strs[v][:40]
                        break
            if ins.mnemonic == 'push' and ins.op_str == 'bp':
                out.write('\n')
            out.write('%04X:%04X  %-20s %s %s%s\n' % (s, ins.address, ins.bytes.hex(), ins.mnemonic, ins.op_str, note))
    out.close()


if __name__ == '__main__':
    main()
