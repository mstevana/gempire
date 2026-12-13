"""MONDE?x.DAT parser (layout per EMPIRE.EXE 0E4F:0005) + trigger/script ("PGM") disassembler
(interpreter EMPIRE.EXE 0E4F:050E).  Written by the game-rules RE pass; see docs/game_rules.md.

usage: python pgm_disasm.py MONDE1B.DAT            -> script listing
       python pgm_disasm.py MONDE1B.DAT objects    -> object (item) table
       python pgm_disasm.py MONDE1B.DAT params     -> damage matrix + world params
"""
import struct, sys
sys.stdout.reconfigure(encoding='utf-8')

import os
BASE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'extracted', 'EMPIRE')


def parse(name):
    d = open(name if os.path.exists(name) else os.path.join(BASE, name), 'rb').read()
    R = {}
    o = 0x70

    def u16():
        nonlocal o
        v = struct.unpack_from('<h', d, o)[0]
        o += 2
        return v
    R['dmg'] = [list(d[r * 14:(r + 1) * 14]) for r in range(8)]
    R['w2558'] = u16()
    R['params'] = struct.unpack_from('<50h', d, o)
    o += 0x64
    n = u16(); R['L2560'] = struct.unpack_from('<%dh' % n, d, o); o += 2 * n
    n = u16(); R['L2564'] = struct.unpack_from('<%dh' % n, d, o); o += 2 * n
    n = u16(); R['T2d78'] = [d[o + i * 0x2e:o + (i + 1) * 0x2e] for i in range(n)]; o += n * 0x2e
    n = u16(); R['T2580'] = [struct.unpack_from('<2h', d, o + 4 * i) for i in range(n)]; o += 4 * n
    R['nstr'] = u16()
    R['nsnd'] = u16()
    n = u16(); R['nobj'] = n
    R['T2594'] = [struct.unpack_from('<5h3B', d, o + 14 * i) for i in range(n + 0x3c)]; o += 14 * (n + 0x3c)
    n = u16(); R['T21c8'] = [struct.unpack_from('<4h', d, o + 8 * i) for i in range(n)]; o += 8 * n
    n = u16(); R['T2228'] = [struct.unpack_from('<2h', d, o + 4 * i) for i in range(n)]; o += 4 * n
    n = u16(); R['T222c'] = [struct.unpack_from('<3h', d, o + 6 * i) for i in range(n)]; o += 6 * n
    n = u16(); R['T258a'] = [struct.unpack_from('<5h', d, o + 10 * i) for i in range(n)]; o += 10 * n
    n = u16(); R['T2568'] = [struct.unpack_from('<3h', d, o + 6 * i) for i in range(n)]; o += 6 * n
    n = u16(); R['B2584'] = d[o:o + n]; o += n
    strs = []
    for i in range(R['nstr']):
        e = d.index(b'\0', o)
        strs.append(d[o:e].decode('cp437'))
        o = e + 1
    R['str'] = strs
    snd = []
    for i in range(R['nsnd']):
        e = d.index(b'\0', o)
        snd.append(d[o:e].decode('cp437'))
        o = e + 1
    R['snd'] = snd
    R['rest'] = len(d) - o
    return R





EV = {0x01: 'Z(touch)', 0x0d: 'PROC', 0x0f: 'D(hit/dmg)', 0x10: 'A(act)', 0x15: 'O(use item)', 0x1a: 'ZI(zone in)', 0x1b: 'ZO(zone out)'}
STAT = {0: 'shield', 1: 'temp', 2: 'oxygen', 3: 'life', 4: 'fatigue', 5: 'charge'}


def tgt(w, R):
    if w == 0:
        return 'self'
    if w < 0:
        return 'inst#%d' % (-w)
    return 'model%d' % w


def dis(R, off, out, S, stop_at_end=False, labels=None):
    b = R['B2584']
    o = off
    while True:
        op = b[o]
        p = o + 1
        rd = lambda n: b[p:p + n]
        w = lambda k: struct.unpack_from('<h', b, p + k)[0]
        be32 = lambda k: struct.unpack_from('>i', b, p + k)[0]
        if op == 0:
            out.append('    %04X END' % o)
            o += 1
            if stop_at_end or o >= len(b):
                return
            continue
        if op == 2:
            s = 'MSG "%s"' % S[b[p]] if b[p] < len(S) else 'MSG %d' % b[p]; n = 1
        elif op == 3:
            src = w(1)
            s = 'SOUND %d (%s) src=%d param=%d' % (b[p], R['snd'][b[p]] if b[p] < len(R['snd']) else '?', src, w(3)); n = 5
        elif op == 4:
            s = 'ZONE_OFF %s' % (b[p] or 'self'); n = 1
        elif op == 5:
            s = 'ZONE_ON %s' % (b[p] or 'self'); n = 1
        elif op == 6:
            s = 'ZONE_TRIGGER %d' % b[p]; n = 1
        elif op == 7:
            s = 'EVENT_A %s, %d' % (tgt(w(0), R), b[p + 2]); n = 3
        elif op == 8:
            s = 'WAIT %d' % w(0) if w(0) else 'WAIT_KEY'; n = 2
        elif op in (9, 10, 11):
            s = '%s %s %d' % ({9: 'ADD', 10: 'SUB', 11: 'SET'}[op], STAT.get(b[p], b[p]), b[p + 1]); n = 2
        elif op == 12:
            s = 'CALL proc%d' % b[p]; n = 1
        elif op == 14:
            s = 'EVENT_D %s, %d' % (tgt(w(0), R), b[p + 2]); n = 3
        elif op == 17:
            s = 'SETPROP self p%d=%d' % (b[p], b[p + 1]); n = 2
        elif op == 18:
            s = 'SETPROP %s p%d=%d' % (tgt(w(0), R), b[p + 2], b[p + 3]); n = 4
        elif op == 19:
            s = 'REDRAW'; n = 0
        elif op == 20:
            sub, a, c = w(0), w(2), w(4)
            names = {0: 'TELEPORT_IF_HAS item%d -> world %d' % (a, c), 1: 'NPC%d.aggression=%d' % (a, c), 2: 'NPC%d.fear=%d' % (a, c),
                     3: 'ENDING', 4: 'IF_WORLD4_VISITS>=2 SHOW inst%d,inst%d' % (a, c)}
            s = 'SPECIAL %d: %s' % (sub, names.get(sub, '%d %d' % (a, c))); n = 6
        elif op == 22:
            s = 'GIVE item%d (%s)' % (b[p], S[R['T2594'][b[p]][2]] if b[p] < len(R['T2594']) else '?'); n = 1
        elif op == 23:
            s = 'DROP item%d (%s)' % (b[p], S[R['T2594'][b[p]][2]] if b[p] < len(R['T2594']) else '?'); n = 1
        elif op == 24:
            s = 'SETPOS self %d,%d,%d' % (be32(0), be32(4), be32(8)); n = 12
        elif op == 25:
            s = 'SETPOS %s %d,%d,%d' % (tgt(w(0), R), be32(2), be32(6), be32(10)); n = 14
        elif op == 28:
            s = 'ANIM_START %s' % tgt(w(0), R); n = 2
        elif op == 29:
            s = 'ANIM_STOP %s' % tgt(w(0), R); n = 2
        elif op == 30:
            s = 'ANIM_GOTO %s label%d' % (tgt(w(0), R), b[p + 2]); n = 3
        elif op == 31:
            s = 'SOLID_ON %s' % tgt(w(0), R); n = 2
        elif op == 32:
            s = 'SOLID_OFF %s' % tgt(w(0), R); n = 2
        elif op == 33:
            s = 'ANIM_DIR %s = +1' % tgt(w(0), R); n = 2
        elif op == 34:
            s = 'ANIM_DIR %s = -1' % tgt(w(0), R); n = 2
        elif op == 35:
            s = 'SETSTATE %s = %d' % (tgt(w(0), R), b[p + 2]); n = 3
        elif op == 36:
            s = 'IF_STATE %s == %d (else skip 1)' % (tgt(w(0), R), b[p + 2]); n = 3
        elif op == 37:
            s = 'SKIP %d' % b[p]; n = 1
        elif op == 38:
            s = 'ASK_YN expect=%s (else skip 1)' % ('Y' if b[p] else 'N'); n = 1
        else:
            out.append('    %04X ??? op %d' % (o, op))
            return
        if labels and o in labels:
            for L in labels[o]: out.append(L)
        out.append('    %04X %s' % (o, s))
        o = p + n
        if o >= len(b):
            return


def main(name):
    R = parse(name)
    S = R['str']
    out = []
    labels = {}
    for i, (t, ev, par, off) in enumerate([struct.unpack('<hBBh', struct.pack('<3h', *x)) for x in R['T2568']]):
        labels.setdefault(off, []).append('trigger %d: %s target=%s param=%d @%04X' % (i, EV.get(ev, 'ev%d' % ev), t, par, off))
    dis(R, 0, out, S, False, labels)
    return out


if __name__ == '__main__':
    what = sys.argv[2] if len(sys.argv) > 2 else 'pgm'
    if what == 'pgm':
        print('\n'.join(main(sys.argv[1])))
    elif what == 'objects':
        R = parse(sys.argv[1]); S = R['str']
        print('idx class model name snd subtype(+8) count(+A) owned(+B) +C')
        for i, t in enumerate(R['T2594'][:R['nobj']]):
            print(i, t[0], t[1], S[t[2]] if 0 <= t[2] < len(S) else '?', t[3], t[4], t[5], t[6], t[7])
    elif what == 'params':
        R = parse(sys.argv[1])
        for r, row in enumerate(R['dmg']):
            print('armour row %d:' % r, row)
        print('params (word offsets 0x00..):', R['params'][:22])
