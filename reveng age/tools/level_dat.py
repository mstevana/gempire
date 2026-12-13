#!/usr/bin/env python3
"""
level_dat.py - parser for Advanced Galactic Empire (Coktel Vision, 1991) level-logic files.

Files (extracted/WORLD/, from WORLD.STK):
    M<p>_<nn>.DAT     numeric level file  (loader 1631:0000, called through 1631:082D)
    M<p>_<nn><L>.DAT  per-language level strings, L = A..E   (string table [0x2888])
    ALL.DAT           global item table + id-range table + global sound list (loader 1631:071B)
    ALL_<L>.DAT       global strings (UI messages, item names)  (string table [0x28C8])
Format and evidence: docs/format_level_dat.md.

Usage:
    python tools/level_dat.py              # every level, strings in language A (English)
    python tools/level_dat.py --lang B     # strings in another language (B fr, C it, D es, E de)
Outputs (assets/levels/):
    ALL.json                 global items / id ranges / sounds / global strings
    M<p>_<nn>.json           every table of the level, named fields, triggers with disassembly
    M<p>_<nn>_script.txt     readable trigger + script listing
The parser checks that each numeric file is consumed to the last byte, that the bytecode
disassembles linearly to its end and that every trigger offset lands on an instruction start.
"""
import glob, json, os, re, struct, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'extracted', 'WORLD')
OUT = os.path.join(ROOT, 'assets', 'levels')

LANGS = {'A': 'English', 'B': 'French', 'C': 'Italian', 'D': 'Spanish', 'E': 'German'}

# --------------------------------------------------------------------------------------------
# Script VM (interpreter 1631:0BBA, dispatch table cs:2B44, 75 entries; operand-length table
# used by IF/SKIP at cs:2AAE).  Operand formats: b=u8, c=s8, w=s16 LE, L=s32 BIG-endian.
# 'X' = handler is the "Fichier PGM error" stub.
# --------------------------------------------------------------------------------------------
OPS = {
    0x00: ('END', ''),
    0x02: ('MSG', 'b'),                 # level string (0 = clear text line)
    0x03: ('SOUND', 'bbw'),             # sound#, count?, rate ; sound<100 level list, >=100 ALL.DAT list
    0x04: ('ZONE_OFF', 'b'),
    0x05: ('ZONE_ON', 'b'),
    0x06: ('ZONE_FIRE', 'b'),
    0x07: ('ACTION', 'wb'),
    0x08: ('WAIT', 'w'),
    0x09: ('STAT_ADD', 'bb'),
    0x0A: ('STAT_SUB', 'bb'),
    0x0B: ('STAT_SET', 'bb'),
    0x0C: ('CALL', 'b'),
    0x0E: ('HIT', 'wb'),
    0x11: ('FX', 'bb'),
    0x12: ('FX_OBJ', 'wbb'),
    0x13: ('X_REDRAW', ''),             # removed in AGE: error stub (skip length 0)
    0x14: ('EXTERN', 'www'),            # 1631:397C, 12 sub-functions
    0x16: ('ITEM_PUT', 'b'),            # global (ALL.DAT) item index
    0x17: ('ITEM_TAKE', 'b'),
    0x18: ('MOVE_SELF', 'LLL'),
    0x19: ('MOVE', 'wLLL'),
    0x1C: ('ACTOR_START', 'w'),
    0x1D: ('ACTOR_STOP', 'w'),
    0x1E: ('ACTOR_GOTO', 'wb'),
    0x1F: ('SOLID_ON', 'w'),
    0x20: ('SOLID_OFF', 'w'),
    0x21: ('ACTOR_FWD', 'w'),
    0x22: ('ACTOR_REV', 'w'),
    0x23: ('SET_VAR', 'wb'),            # object var (+0xA, low 7 bits)
    0x24: ('IF_VAR', 'wb'),             # w<0 object var, w>0 global var, 0 self
    0x25: ('SKIP', 'b'),
    0x26: ('IF_YESNO', 'b'),
    0x27: ('MOVE_NEAR_PLAYER', 'wwww'), # obj index (>=0), dx, dy, dz  ("CLOSE")
    0x2B: ('SET_FLAG80', 'wb'),         # object +0xA bit 7
    0x2C: ('NPC_GIVE', 'bb'),           # npc, item -> npc.held_item; item leaves inventory
    0x2D: ('MOVE_TO_OBJ', 'ww'),        # obj index (>=0), source obj (0 = self)  ("MOVE_OBJ")
    0x2E: ('PALETTE', 'ccccb'),         # colour, r, g, b, pad
    0x30: ('STASH', 'bb'),              # confiscate inventory items first..last
    0x31: ('UNSTASH', ''),
    0x32: ('X_32', 'bb'),               # error stub (skip length 2)
    0x33: ('ANIM_START', 'bbb'),        # seq, flags, link
    0x34: ('ANIM_SET', 'bbb'),
    0x35: ('ANIM_STOP', 'b'),
    0x36: ('ANIM_RESUME', 'b'),
    0x37: ('HOTSPOT', 'bb'),            # 2D hotspot i, 1 = on / else off
    0x38: ('SOUND_SRC', 'w'),           # source object for the next SOUND
    0x39: ('SOUND_LOAD', 'b'),
    0x3A: ('SOUND_FREE', 'b'),
    0x3B: ('PICTURE', 'bbb'),           # level string (file name), y, height
    0x3C: ('VIEW_MODE', 'b'),           # [0x2832] 0/1/2
    0x3D: ('X_3D', 'b'),                # error stub (skip length 1)
    0x3E: ('SET_ENTRY', 'b'),           # [0x25DA]: action code fired on -999 at next level entry
    0x3F: ('SAY', 'ww'),                # DIALOG<L>.DAG line, radius
    0x40: ('SAY_CLEAR', ''),
    0x41: ('SET_GVAR', 'bb'),           # global var[a] = b
    0x42: ('CALL_VAR', 'wb'),           # CALL label (var + base)
    0x43: ('INC_VAR', 'w'),
    0x44: ('SET_CLICK_ACTION', 'w'),    # [0x254A] = var + 50
    0x45: ('SET_GLOBAL_TIMERS', 'b'),   # [0x280C]: enables key-0 AT timers
    0x46: ('AFTER', 'bb'),              # frames, label
    0x47: ('NOP', ''),
    0x48: ('ACTOR_ATTACH', 'ww'),       # actor(obj) +0x5E = v (0 -> -1)
    0x4A: ('AFTER2', 'bb'),             # time units, label
}
for _op in (0x01, 0x0D, 0x0F, 0x10, 0x15, 0x1A, 0x1B, 0x28, 0x29, 0x2A, 0x2F, 0x49):
    OPS[_op] = ('X_%02X' % _op, None)   # error stub, not skippable

# operand-length table cs:2AAE (used by IF_*/SKIP); 'X' = "GOTO non code" fatal
SKIPLEN = [0, 'X', 1, 4, 1, 1, 1, 3, 2, 2, 2, 2, 1, 'X', 3, 'X', 'X', 2, 4, 0, 6, 'X', 1, 1, 12, 14,
           'X', 'X', 2, 2, 3, 2, 2, 2, 2, 3, 3, 1, 1, 8, 'X', 'X', 'X', 3, 2, 4, 5, 'X', 2, 0, 2, 3, 3,
           1, 1, 2, 2, 1, 1, 3, 1, 1, 1, 4, 0, 2, 3, 2, 2, 1, 2, 0, 4, 'X', 2]
FMTLEN = {'b': 1, 'c': 1, 'w': 2, 'L': 4}

EVENTS = {
    0x01: ('zone_contact', 'Z', '1631:30AB'),
    0x0D: ('label', '-', '1631:2CFC'),
    0x0F: ('hit', 'D', '1631:3702'),
    0x10: ('action', 'A', '1631:2DFF'),
    0x15: ('item', 'O', '1631:3678'),
    0x1A: ('zone_enter', 'ZI', '1631:2BDA'),
    0x1B: ('zone_leave', 'ZO', '1631:2C6B'),
    0x28: ('near_once', 'EV', '1631:32B2'),
    0x29: ('near_repeat', 'AT', '1631:32B2'),
    0x2A: ('near_once_done', '-', '1631:34EA'),
    0x2F: ('seq_event_ES', 'ES', '1631:389C'),
    0x49: ('seq_event_EP', 'EP', '1631:390C'),
}

EXTERN_SUB = {
    1: 'npc[a].fire_period(+1B)=b', 2: 'npc[a].sway(+16)=b', 3: 'end_game', 4: 'goto_level(p=a,n=b,cache)',
    5: 'goto_level(p=a,n=b)', 6: 'gvar[a+1]=b', 7: 'npc[a].mode(+22)=b',
    8: 'npc[a].mode(+22)=b after dialogue', 9: 'clock[0x96F]=a', 10: 'freeze_player([0x863])=a',
    11: 'reload_sprite_sheet(str a)', 12: 'hide_dead_npcs_and_creatures',   # handlers cs:3D15 (fixed 2026-10-03)
}

ACTION_CODES = {99: 'use/new-game(hi)', 98: 'new-game(lo)', 89: 'reenter(hi)', 88: 'reenter(lo)',
                97: 'near', 84: 'switched on', 85: 'switched off', 95: 'restored'}


def u16(d, p): return struct.unpack_from('<H', d, p)[0]
def s16(d, p): return struct.unpack_from('<h', d, p)[0]


def strings_file(path):
    """u16 count + count ASCIIZ (CP850)."""
    if not os.path.exists(path):
        return []
    d = open(path, 'rb').read()
    n = u16(d, 0); p = 2; out = []
    for _ in range(n):
        e = d.index(b'\0', p); out.append(d[p:e].decode('cp850')); p = e + 1
    return out


def disassemble(code):
    """Linear sweep from 0 (valid: every file decodes to its last byte). -> list of (pc, op, args)."""
    pc = 0; out = []
    while pc < len(code):
        op = code[pc]; name, fmt = OPS.get(op, ('X_%02X' % op, None))
        if fmt is None:
            raise ValueError('bad opcode %02X at %d' % (op, pc))
        p = pc + 1; args = []
        for f in fmt:
            if f == 'b': args.append(code[p]); p += 1
            elif f == 'c': args.append(struct.unpack_from('<b', code, p)[0]); p += 1
            elif f == 'w': args.append(s16(code, p)); p += 2
            elif f == 'L': args.append(struct.unpack_from('>i', code, p)[0]); p += 4
        assert p - pc - 1 == SKIPLEN[op], (op, p - pc - 1, SKIPLEN[op])
        out.append((pc, op, args)); pc = p
    return out


def objref(k):
    if k == 0: return 'self'
    if k == -999: return 'WORLD'
    if k == 12345 or k == -12345: return 'PLAYER'
    if k <= -1000: return 'hotspot%d' % (-k - 1000)
    if k < 0: return 'obj#%d' % -k
    cls = {88: 'id88(any NPC 31..99)', 999: 'id999(any creature 2..30)', 800: 'id800(800..809)'}
    return cls.get(k, 'id%d' % k)


def fmt_ins(op, args, lstr, snd_lvl, snd_all):
    name = OPS[op][0]
    def q(i, tab):
        return ('"%s"' % tab[i]) if 0 <= i < len(tab) else '#%d' % i
    if op == 0x02:
        return 'MSG %s' % (q(args[0], lstr) if args[0] else '<clear>')
    if op == 0x03:
        s = args[0]; v = 0x100 - s if s > 0x7F else s
        nm = (snd_all[v - 100] if v >= 100 and v - 100 < len(snd_all) else
              snd_lvl[v] if v < len(snd_lvl) else '#%d' % v)
        return 'SOUND %d(%s) count=%d rate=%d' % (s, nm if s else 'stop', args[1], args[2])
    if op in (0x07, 0x0E):
        return '%s %s %d%s' % (name, objref(args[0]), args[1],
                               (' (%s)' % ACTION_CODES[args[1]]) if op == 7 and args[1] in ACTION_CODES else '')
    if op == 0x12:
        return 'FX_OBJ %s bit=%d val=%d' % (objref(args[0]), args[1], args[2])
    if op == 0x11:
        return 'FX bit=%d val=%d' % tuple(args)
    if op == 0x14:
        return 'EXTERN %d %d %d   ; %s' % (args[0], args[1], args[2], EXTERN_SUB.get(args[0], '?'))
    if op in (0x19,):
        return 'MOVE %s (%d,%d,%d)' % (objref(args[0]), args[1], args[2], args[3])
    if op in (0x1C, 0x1D, 0x1F, 0x20, 0x21, 0x22, 0x38, 0x43):
        return '%s %s' % (name, objref(args[0]) if op != 0x43 or args[0] <= 0 else 'gvar%d' % args[0])
    if op in (0x1E, 0x23, 0x2B):
        return '%s %s %d' % (name, objref(args[0]), args[1])
    if op == 0x24:
        tgt = ('gvar%d' % args[0]) if args[0] > 0 else objref(args[0]) + '.var'
        return 'IF_VAR %s == %d' % (tgt, args[1])
    if op == 0x42:
        tgt = ('gvar%d' % args[0]) if args[0] > 0 else objref(args[0]) + '.var'
        return 'CALL_VAR label(%s + %d)' % (tgt, args[1])
    if op == 0x44:
        tgt = ('gvar%d' % args[0]) if args[0] > 0 else objref(args[0]) + '.var'
        return 'SET_CLICK_ACTION %s+50' % tgt
    if op == 0x41:
        return 'SET_GVAR gvar%d = %d' % (args[0], args[1])
    if op == 0x3B:
        return 'PICTURE %s y=%d h=%d' % (q(args[0], lstr) if args[0] else '<default>', args[1], args[2])
    if op in (0x16, 0x17, 0x30):
        return '%s %s' % (name, ' '.join('item%d' % a for a in args))
    if op == 0x2C:
        return 'NPC_GIVE npc%d item%d' % tuple(args)
    if op in (0x2D, 0x27, 0x48):
        return '%s %s' % (name, ' '.join([objref(args[0]) if args[0] < 0 else ('obj#%d' % args[0] if op != 0x48 else objref(args[0]))]
                                          + [str(a) for a in args[1:]]))
    if op == 0x3F:
        return 'SAY dlg%d radius=%d' % tuple(args)
    return (name + ' ' + ' '.join(str(a) for a in args)).strip()


def parse_all(lang):
    d = open(os.path.join(SRC, 'ALL.DAT'), 'rb').read()
    nsnd = u16(d, 0); nitems = u16(d, 2); p = 4
    gstr = strings_file(os.path.join(SRC, 'ALL_%s.DAT' % lang))
    items = []
    for i in range(nitems):
        r = d[p:p + 22]; p += 22
        w = struct.unpack('<11h', r)
        items.append({'index': i, 'rt_obj': w[0], 'name_str': r[2], 'name': gstr[r[2]] if r[2] < len(gstr) else None,
                      'class': r[3], 'held_by_npc': r[3] >= 10, 'f04': r[4], 'kind': r[5], 'f06': r[6],
                      'charge': r[7], 'in_inventory': r[8], 'f09': r[9], 'f0A': w[5], 'f0C': w[6],
                      'home_level': w[7], 'home_obj': w[8], 'model': w[9], 'level': w[10],
                      'raw': r.hex(' ')})
    ranges = [list(struct.unpack_from('<2h', d, p + 4 * i)) for i in range(16)]; p += 64
    sounds = []
    for _ in range(nsnd):
        e = d.index(b'\0', p); sounds.append(d[p:e].decode('cp850')); p = e + 1
    assert p == len(d), 'ALL.DAT not consumed'
    return {'file': 'ALL.DAT', 'size': len(d), 'items': items, 'id_ranges': ranges,
            'sounds': sounds, 'strings_lang': lang, 'strings': gstr}


NPC_NAMES = {0x00: ('hp', 'w'), 0x02: ('rt_bob', 'w'), 0x08: ('rt_sway', 'w'), 0x0A: ('obj_index', 'w'),
             0x0C: ('rt_dx32', 'l'), 0x10: ('rt_dz32', 'l'), 0x14: ('rt_heading', 'w'), 0x16: ('sway_period', 'B'),
             0x17: ('rt_freeze', 'B'), 0x18: ('rt_fire_count', 'B'), 0x19: ('rt_fire_delay', 'B'),
             0x1A: ('speed', 'B'), 0x1B: ('fire_period', 'B'), 0x1C: ('shot_param', 'B'), 0x1D: ('shot_type', 'B'),
             0x1E: ('f1E', 'B'), 0x1F: ('f1F', 'B'), 0x20: ('f20', 'B'), 0x21: ('f21', 'B'), 0x22: ('mode', 'B'),
             0x23: ('held_item', 'B'), 0x24: ('rt_dormant', 'B'), 0x25: ('name_str', 'B')}


def decode_npc(r, lstr):
    e = {}
    for off, (nm, f) in NPC_NAMES.items():
        if f == 'w': e[nm] = s16(r, off)
        elif f == 'l': e[nm] = struct.unpack_from('<i', r, off)[0]
        else: e[nm] = r[off]
    e['name'] = lstr[e['name_str']] if e['name_str'] < len(lstr) else None
    e['raw'] = r.hex(' ')
    return e


def parse_level(name, lang, allr):
    path = os.path.join(SRC, name + '.DAT')
    d = open(path, 'rb').read()
    lstr = strings_file(os.path.join(SRC, name + lang + '.DAT'))
    res = {'file': name + '.DAT', 'size': len(d), 'planet': int(name[1]), 'sublevel': int(name[3:5]),
           'level_code': int(name[1]) * 100 + int(name[3:5]), 'strings_lang': lang}
    hb = d[0]
    res['header'] = {'byte0': hb, 'byte1': d[1],
                     'mode': '3D world' if hb == 0 else '2D view, window height %d px' % hb}
    p = 2
    sp = []
    for i in range(32):
        r = d[p + 14 * i:p + 14 * i + 14]
        if any(r):
            sp.append({'id': i, 'name_str': u16(r, 0), 'name': lstr[u16(r, 0)] if u16(r, 0) < len(lstr) else None,
                       'f02': r[2], 'f03': r[3], 'hp': u16(r, 4), 'f06': r[6], 'f07': r[7], 'f08': r[8], 'f09': r[9],
                       'f0A': r[10], 'f0B': r[11], 'f0C': r[12], 'f0D': r[13], 'raw': r.hex(' ')})
    res['creature_species'] = sp; p += 0x1C0
    res['segment_repeaters'] = [dict(zip(('obj', 'spacing_lowdetail', 'f4', 'spacing'), struct.unpack_from('<4h', d, p + 8 * i)))
                                for i in range(16) if s16(d, p + 8 * i) != -1]
    p += 0x80
    n = u16(d, p); res['list_27ce'] = list(struct.unpack_from('<%dh' % n, d, p + 2)); p += 2 + 2 * n
    n = u16(d, p); res['list_27f0'] = list(struct.unpack_from('<%dh' % n, d, p + 2)); p += 2 + 2 * n
    res['word_27d0'] = s16(d, p); p += 2
    res['params'] = list(struct.unpack_from('<50h', d, p)); p += 0x64
    n = u16(d, p); p += 2
    res['npcs'] = [dict(index=i, **decode_npc(d[p + 38 * i:p + 38 * i + 38], lstr)) for i in range(n)]
    p += 38 * n
    nsnd = u16(d, p); p += 2
    nt = u16(d, p); p += 2
    trig = []
    for i in range(nt):
        k, a2, a4, ev, prm, off = struct.unpack_from('<hhhBBH', d, p + 10 * i)
        if ev in (0x28, 0x29, 0x2A):
            kref = ('obj#%d' % k) if k else 'global'       # EV/AT key = object INDEX (positive)
        elif ev in (0x10, 0x0F):
            kref = objref(k)
        else:
            kref = k                                       # zone id, label, item index, sequence code
        trig.append({'index': i, 'key': k, 'key_ref': kref,
                     'w2_reload': a2, 'w4_filter_or_counter': a4, 'event': ev,
                     'event_name': EVENTS.get(ev, ('?',))[0], 'param': prm, 'offset': off})
    p += 10 * nt
    L = u16(d, p); code = d[p + 2:p + 2 + L]; p += 2 + L
    snd = []
    for _ in range(nsnd):
        e = d.index(b'\0', p); snd.append(d[p:e].decode('cp850')); p = e + 1
    assert p == len(d), '%s: %d bytes left' % (name, len(d) - p)
    res['sounds'] = snd
    res['strings'] = lstr
    ins = disassemble(code)
    starts = {pc for pc, _, _ in ins}
    assert all(t['offset'] in starts for t in trig), name + ': trigger offset not on an instruction'
    res['code_size'] = L
    res['triggers'] = trig
    res['script'] = [{'pc': pc, 'op': op, 'text': fmt_ins(op, a, lstr, snd, allr['sounds'])} for pc, op, a in ins]
    return res


def listing(res):
    out = ['; %s  (%d bytes, planet %d sub-level %d, %s)  strings: %s' % (
        res['file'], res['size'], res['planet'], res['sublevel'], res['header']['mode'], LANGS[res['strings_lang']])]
    out.append('; %d NPCs, %d creature species, %d triggers, %d bytes of bytecode' % (
        len(res['npcs']), len(res['creature_species']), len(res['triggers']), res['code_size']))
    for n in res['npcs']:
        out.append(';   NPC%-2d obj#%-4d hp=%-4d mode=%d held=%s name=%s' % (
            n['index'], n['obj_index'], n['hp'], n['mode'], n['held_item'] if n['held_item'] != 99 else '-', n['name']))
    for s in res['creature_species']:
        out.append(';   species id%-2d hp=%-3d name=%s' % (s['id'], s['hp'], s['name']))
    byoff = {}
    for t in res['triggers']:
        byoff.setdefault(t['offset'], []).append(t)
    for pc_i, s in enumerate(res['script']):
        for t in byoff.get(s['pc'], []):
            ev = EVENTS.get(t['event'], ('ev%02X' % t['event'], '', ''))[0]
            extra = ''
            if t['event'] == 0x01: extra = ' obj=%s' % objref(t['w4_filter_or_counter'])
            if t['event'] in (0x28, 0x29): extra = ' count=%d' % t['w2_reload']
            prm = t['param']
            if t['event'] == 0x10 and prm in ACTION_CODES: prm = '%d(%s)' % (prm, ACTION_CODES[prm])
            out.append('')
            out.append('T%-3d on %s key=%s param=%s%s' % (t['index'], ev, t['key_ref'], prm, extra))
        out.append('  %04d  %s' % (s['pc'], s['text']))
    return '\n'.join(out) + '\n'


def main(argv):
    lang = 'A'
    if '--lang' in argv:
        lang = argv[argv.index('--lang') + 1].upper()
    os.makedirs(OUT, exist_ok=True)
    allr = parse_all(lang)
    json.dump(allr, open(os.path.join(OUT, 'ALL.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    names = sorted(os.path.basename(f)[:-4] for f in glob.glob(os.path.join(SRC, 'M?_??.DAT')))
    for nm in names:
        r = parse_level(nm, lang, allr)
        json.dump(r, open(os.path.join(OUT, nm + '.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
        open(os.path.join(OUT, nm + '_script.txt'), 'w', encoding='utf-8').write(listing(r))
        print('%s.DAT %6d bytes  %-28s npc=%-2d species=%-2d trig=%-3d code=%-5d strings=%d sounds=%d' % (
            nm, r['size'], r['header']['mode'], len(r['npcs']), len(r['creature_species']), len(r['triggers']),
            r['code_size'], len(r['strings']), len(r['sounds'])))


if __name__ == '__main__':
    main(sys.argv)
