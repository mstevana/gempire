#!/usr/bin/env python3
"""
monde_dat.py - parser for Galactic Empire (Coktel Vision, 1990) MONDE<n><v>.DAT level-logic files.

The file is the world's complete *game-state blob*: EMPIRE/EMP2/EMP3 load it whole with 0E4F:0363
(-> 0E4F:0005 "bind tables") and a savegame stores it back unchanged in size (0C0D:00BE / 0C0D:135D).
See docs/format_monde_dat.md for the format and the evidence (function addresses).

Usage:
    python tools/monde_dat.py                  # parse every extracted/EMPIRE/MONDE*.DAT
    python tools/monde_dat.py MONDE1B.DAT ...  # parse selected files
Outputs (in assets/worlds/):
    MONDE<n><v>_entities.json   full decode (all tables, named fields, disassembled trigger scripts)
    MONDE<n><v>_summary.csv     one row per NPC/item/trigger (flat overview)
    MONDE<n><v>_script.txt      readable listing of the trigger scripts
If assets/worlds/MONDE<n>.json (the .3DW decode made by tools/world3dw.py) exists, object references
(negative keys = object index, positive keys = object id) are annotated with model name and position.
"""
import csv, json, os, struct, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'extracted', 'EMPIRE')
OUT = os.path.join(ROOT, 'assets', 'worlds')

# ----------------------------------------------------------------------------------------------
# Record layouts. Each field: (name, struct-format, offset). Filled from the analysis documented
# in docs/format_monde_dat.md.
# ----------------------------------------------------------------------------------------------
ENTITY_SIZE_NEW = 0x2E   # shipped EXEs (B = French, E = German)
ENTITY_SIZE_OLD = 0x2D   # A/C/D files: older build, one byte shorter + an extra empty u16 table

ENTITY_FIELDS = []       # filled below (ENTITY_SPEC)
ITEM_FIELDS = []         # filled below (ITEM_SPEC)

# script opcodes: code -> (mnemonic, operand format) ; b=u8, w=s16 LE, L=s32 BIG-endian
OPCODES = {
    0x00: ('END', ''),
    0x02: ('MSG', 'b'),
    0x03: ('SOUND', 'bww'),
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
    0x13: ('REDRAW', ''),
    0x14: ('SPECIAL', 'www'),
    0x16: ('ITEM_PUT', 'b'),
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
    0x23: ('SET_VAR', 'wb'),
    0x24: ('IF_VAR', 'wb'),
    0x25: ('SKIP', 'b'),
    0x26: ('IF_YESNO', 'b'),
}

# trigger (event) types in the 6-byte trigger table
EVENTS = {
    0x01: 'zone_contact',   # 'Z%d %d'  0E4F:19A3  key=zone id, param=object (0=any)
    0x0D: 'label',          # 0E4F:1755 target of script op CALL (key=label)
    0x0F: 'hit',            # 'D%d %d'  0E4F:1AC2  key=object, param=weapon/damage kind (0=any)
    0x10: 'action',         # 'A%d %d'  0E4F:180B  key=object, param=action code (0=any)
    0x15: 'item',           # 'O%d %d'  0E4F:1A38  key=item slot, param 1=picked up 2=dropped 3=used
    0x1A: 'zone_enter',     # 'ZI%d'    0E4F:164F  key=zone id
    0x1B: 'zone_leave',     # 'ZO%d'    0E4F:16D2  key=zone id
}
ACTION_PARAMS = {99: 'use/touch', 98: 'low-detail world init', 97: 'player near',
                 84: 'item switched on', 85: 'item switched off'}
HIT_PARAMS = {98: 'killed', 96: 'neutralised (weapon kind 7/8)'}
ITEM_PARAMS = {1: 'picked up', 2: 'dropped', 3: 'used'}
# player meters, words at DS:0xD90 + 2*i (clamped by 20C2:0FE0)
PLAYER_STATS = {0: 'armour_charge(0-49)', 1: 'temperature(0-19,10=ok)', 2: 'oxygen(0-19)', 3: 'health(0-137)',
                4: 'fatigue?(<=health)', 5: 'energy(0-63)'}


def u16(d, p): return struct.unpack_from('<H', d, p)[0]
def s16(d, p): return struct.unpack_from('<h', d, p)[0]


def detect_layout(d):
    """Return (entity_size, has_extra_u16) that consumes the file exactly."""
    for es, extra in ((ENTITY_SIZE_NEW, False), (ENTITY_SIZE_OLD, True)):
        try:
            if _walk(d, es, extra)['end'] == len(d):
                return es, extra
        except Exception:
            pass
    raise ValueError('unrecognised MONDE layout')


def _walk(d, es, extra):
    """Walk the table layout of loader 0E4F:0005; returns offsets/counts."""
    L = {}
    p = 0x70
    L['start_value'] = s16(d, p); p += 2
    L['params_off'] = p; p += 0x64
    for key, size in (('list_a', 2), ('list_b', 2), ('entities', es)):
        n = u16(d, p); L[key] = (n, p + 2, size); p += 2 + n * size
    if extra:
        L['old_extra'] = s16(d, p); p += 2
    n = u16(d, p); L['zone_weights'] = (n, p + 2, 4); p += 2 + n * 4
    L['n_messages'] = u16(d, p); L['n_sounds'] = u16(d, p + 2); p += 4
    n = u16(d, p); L['items'] = (n, p + 2, 14); p += 2 + (n + 60) * 14
    for key, size in (('tab_e', 8), ('tab_f', 4), ('tab_g', 6), ('tab_h', 10), ('triggers', 6)):
        n = u16(d, p); L[key] = (n, p + 2, size); p += 2 + n * size
    n = u16(d, p); L['script'] = (n, p + 2); p += 2 + n
    strs = []
    for _ in range(L['n_messages'] + L['n_sounds']):
        e = d.index(b'\0', p); strs.append((p, d[p:e])); p = e + 1
    L['strings'] = strs
    L['end'] = p
    return L


def decode_fields(rec, spec):
    out = {}
    for name, fmt, off in spec:
        v = struct.unpack_from('<' + fmt, rec, off)
        out[name] = v[0] if len(v) == 1 else list(v)
    return out


def disassemble(code, start=0, stop_at_end=False):
    p = start; out = []
    while p < len(code):
        op = code[p]; a = p; p += 1
        if op not in OPCODES:
            out.append({'off': a, 'op': 'DB', 'args': [op]}); continue
        name, fmt = OPCODES[op]; args = []
        for c in fmt:
            if c == 'b': args.append(code[p]); p += 1
            elif c == 'w': args.append(s16(code, p)); p += 2
            elif c == 'L': args.append(struct.unpack_from('>i', code, p)[0]); p += 4
        out.append({'off': a, 'op': name, 'args': args})
        if stop_at_end and op == 0:
            break
    return out


class World3DW:
    """Optional cross-reference to the .3DW decode (assets/worlds/MONDE<n>.json)."""
    def __init__(self, n):
        self.obj = []
        path = os.path.join(OUT, 'MONDE%d.json' % n)
        if os.path.exists(path):
            j = json.load(open(path, encoding='utf-8'))
            self.obj = j.get('objects', [])
            self.zones = j.get('zones', [])
        else:
            self.zones = []

    def ref(self, key):
        """Describe a trigger/script object reference: <0 = object index, >0 = object id."""
        if not self.obj:
            return None
        if key < 0 and -key < len(self.obj):
            o = self.obj[-key]
            return 'obj#%d %s id=%d @%s' % (-key, o['model'], o['id'], o['pos'])
        if key > 0:
            hits = [o for o in self.obj if o['id'] == key]
            if hits:
                models = sorted({o['model'] for o in hits})
                return 'id %d: %d obj (%s)' % (key, len(hits), ','.join(models))
        return None


def fmt_ins(ins, msgs, sounds, w3):
    op, a = ins['op'], ins['args']
    s = '%-11s %s' % (op, ' '.join(str(x) for x in a))
    note = ''
    if op == 'MSG' and a[0] < len(msgs):
        note = '"%s"' % msgs[a[0]]
    elif op == 'SOUND':
        # |vs| = repeat*1000 + src (0E4F:05B2..0670): repeat 0 = loop until the next sound; src 0 = self,
        # 999 = anywhere, else obj index (vs<0) / id (vs>0); except 999, the source must be in the drawn list
        # (2851:0007), self included
        rep, src = divmod(abs(a[1]), 1000)
        snd = sounds[a[0]] if a[0] < len(sounds) else '?'
        where = 'self (if drawn)' if src == 0 else ('anywhere' if src == 999 else
                                                    ('obj#%d (if drawn)' % src if a[1] < 0 else 'id %d (if drawn)' % src))
        note = 'sound %d %s repeat=%s src=%s rate=%d%s' % (a[0], snd, rep if rep else 'loop', where, a[2],
                                                          ' (1/20 chance)' if a[0] == 2 else '')
    elif op in ('STAT_ADD', 'STAT_SUB', 'STAT_SET'):
        note = PLAYER_STATS.get(a[0], '?')
    elif op == 'SPECIAL':
        sub, idx, val = a
        note = {0: 'teleport: if item %d carried, ask Y/N, then go to planet %d' % (idx, val),
                1: 'NPC[%d].aggression += %d' % (idx, val),
                2: 'NPC[%d].fear += %d' % (idx, val),
                3: 'end game (world=-2)',
                4: 'if planet-4 visits>=2 hide objects #%d and #%d' % (idx, val)}.get(sub, '?')
    elif op in ('ACTION', 'HIT', 'FX_OBJ', 'MOVE', 'ACTOR_START', 'ACTOR_STOP', 'ACTOR_GOTO', 'SOLID_ON',
                'SOLID_OFF', 'ACTOR_FWD', 'ACTOR_REV', 'SET_VAR', 'IF_VAR') and w3 is not None:
        k = a[0]
        if k == 0:
            note = 'self'
        elif k == 12345:
            note = 'player'
        else:
            note = w3.ref(k) or ''
    if op in ('FX', 'FX_OBJ'):
        # 0E4F:03CE; instance flag 0x8000 = visible (format_monde_dat.md section 8)
        bit, val = a[-2], a[-1]
        fx = ('clear all FX' if (bit, val) == (99, 99) else
              ('hide' if val == 0 else 'show') if bit == 0 else '')
        if fx:
            note = fx + ((' ' + note) if note else '')
    elif op == 'ITEM_PUT':
        note = 'item %d into the inventory, hide its object' % a[0]
    elif op == 'ITEM_TAKE':
        note = 'item %d out of the inventory, dropped visible at the player' % a[0]
    return s + (('   ; ' + note) if note else '')


def parse(path):
    d = open(path, 'rb').read()
    name = os.path.splitext(os.path.basename(path))[0]
    world = int(name[5]); variant = name[6]
    es, extra = detect_layout(d)
    L = _walk(d, es, extra)
    w3 = World3DW(world)

    strings = [s.decode('cp437') for _, s in L['strings']]
    msgs = strings[:L['n_messages']]
    sounds = strings[L['n_messages']:]

    res = {'file': os.path.basename(path), 'world': world, 'variant': variant,
           'layout': 'new (46-byte entities)' if es == ENTITY_SIZE_NEW else 'old (45-byte entities + extra u16)',
           'size': len(d)}
    res['header_0x70'] = decode_header(d[:0x70])
    res['params'] = decode_params(d[L['params_off']:L['params_off'] + 0x64])

    def table(key):
        n, off, size = L[key]
        return [d[off + i * size: off + (i + 1) * size] for i in range(n)]

    res['collision_box_ids'] = [s16(r, 0) for r in table('list_a')]     # list A, 20C2:06AC
    res['background_ids'] = [s16(r, 0) for r in table('list_b')]        # list B, 20C2:02DB
    res['horizon_view_threshold'] = L['start_value']                    # [0x2558], 2243:15DA
    if extra:
        res['old_extra_u16'] = L['old_extra']

    ents = []
    for i, r in enumerate(table('entities')):
        e = {'index': i}
        e.update(decode_entity(r, msgs, w3))
        e['raw'] = r.hex(' ')
        ents.append(e)
    res['entities'] = ents

    res['zone_weights'] = [decode_zone_weight(r) for r in table('zone_weights')]

    n, off, size = L['items']
    items = []
    for i in range(n + 60):
        r = d[off + i * 14: off + (i + 1) * 14]
        if i >= n and not any(r):
            continue
        it = {'index': i, 'spare_slot': i >= n}
        it.update(decode_item(r, msgs, w3))
        it['raw'] = r.hex(' ')
        items.append(it)
    res['items'] = items
    res['n_items'] = n
    byidx = {it['index']: it for it in items}
    for e in ents:
        if e['held_item'] in byidx:
            e['held_item_name'] = byidx[e['held_item']]['name']

    # the player's body/start = first 3DW object with id 99 (1B7D:1202..1277); not stored in the .DAT
    if w3.obj:
        pl = [o for o in w3.obj if o['id'] == 99]
        if pl:
            o = pl[0]
            res['player_start'] = {'obj_index': o['index'], 'model': o['model'], 'pos': o['pos'],
                                   'angles': o.get('angles', o.get('yaw')), 'matrix': o.get('matrix'),
                                   'source': '.3DW object with id 99 (1B7D:1211)'}

    res['animal_variants_e'] = [decode_e(r, w3) for r in table('tab_e')]
    res['animal_parts_f'] = [decode_f(r, w3) for r in table('tab_f')]
    res['animal_races_g'] = [decode_g(r) for r in table('tab_g')]
    res['detector_modes_h'] = [decode_h(r, msgs) for r in table('tab_h')]

    n, soff = L['script']
    code = d[soff:soff + n]
    trig = []
    for i, r in enumerate(table('triggers')):
        key, ev, param, off = struct.unpack('<hBBH', r)
        t = {'index': i, 'key': key, 'event': EVENTS.get(ev, 'unknown_%#x' % ev), 'event_code': ev,
             'param': param, 'script_offset': off}
        pn = {0x10: ACTION_PARAMS, 0x0F: HIT_PARAMS, 0x15: ITEM_PARAMS}.get(ev, {}).get(param)
        if ev in (0x10, 0x0F) and param == 0:
            pn = 'any'
        if pn:
            t['param_meaning'] = pn
        if ev == 0x10 and 0 < param < 84 and param not in ACTION_PARAMS:
            t['param_meaning'] = 'player uses item of kind %d (%s) on it' % (param, OBJECT_KINDS.get(param, '?'))
        if ev == 0x15:
            t['key_meaning'] = 'item %d %s' % (key, byidx[key]['name'] if key in byidx else '')
        elif key == -999:
            t['key_meaning'] = 'world (startup)'
        elif key == 999:
            t['key_meaning'] = 'id 999 = dynamic objects (animals)'
        elif key == 0 and ev != 0x15:
            t['key_meaning'] = 'any object'
        elif key == 88 and ev == 0x0F:
            t['key_meaning'] = 'id 88 = every NPC body'
        elif w3.obj and -key < len(w3.obj) and key < 0 and w3.obj[-key]['id'] == 99:
            t['key_meaning'] = 'player body (obj#%d)' % -key
        elif ev in (0x1A, 0x1B, 0x01):
            t['key_meaning'] = 'zone id %d' % key
        elif ev == 0x15:
            t['key_meaning'] = 'item %d' % key
        else:
            ref = w3.ref(key)
            if ref:
                t['key_meaning'] = ref
        t['script'] = [fmt_ins(x, msgs, sounds, w3) for x in disassemble(code, off, stop_at_end=True)]
        trig.append(t)
    res['triggers'] = trig
    res['script_bytes'] = n
    res['script_code_hex'] = bytes(code[:n]).hex()  # raw bytecode for runtime VMs (trigger offsets index into it)
    res['messages'] = msgs
    res['sounds'] = sounds
    res['_listing'] = listing(code, trig, msgs, sounds, w3)
    return res


def listing(code, trig, msgs, sounds, w3):
    starts = {}
    for t in trig:
        starts.setdefault(t['script_offset'], []).append(t)
    lines = []
    for ins in disassemble(code):
        for t in starts.get(ins['off'], []):
            lines.append('')
            desc = 'T%d  on %s key=%d%s param=%d%s' % (
                t['index'], t['event'], t['key'], (' (%s)' % t['key_meaning']) if 'key_meaning' in t else '',
                t['param'], (' (%s)' % t['param_meaning']) if 'param_meaning' in t else '')
            lines.append(desc)
        lines.append('  %5d  %s' % (ins['off'], fmt_ins(ins, msgs, sounds, w3)))
    return lines


# ---- per-table decoders (field names documented in docs/format_monde_dat.md) ------------------

def decode_header(h):
    """0x70 bytes = damage multiplier matrix [8 armour classes][14 weapon types] (1585:1CB3):
    damage = weapon_damage * hdr[armour_class*14 + weapon_type-1]."""
    return {'damage_multiplier': [list(h[r * 14:(r + 1) * 14]) for r in range(8)],
            'rows': 'armour_class 0..7', 'columns': 'weapon_type 1..14'}


# 0x64-byte params block [0x2230], 50 x s16, keyed by byte offset
PARAM_NAMES = {
    0x00: 'animal_detect_range',      # [0x2328], 03A5:3A36
    0x02: 'animal_contact_range',     # [0x232A], 03A5:1320 ("No Steak !")
    0x04: 'animal_state_timer',       # u8 -> animal +0xB on hit/contact, 03A5:1CB9 (guess)
    0x06: 'laser_barrier_power',      # u8, kind-12 shot when the player touches a laser fence, 1F65:107B
    0x08: 'talk_range',               # 07A4:09C1 (Interlocuteur hors de portee)
    0x0A: 'reach_range',              # 07A4:1F1C (Objet hors d'atteinte)
    0x0C: 'npc_sight_range',          # 1585:03E7
    0x0E: 'npc_fire_cooldown',        # u8 -> NPC +0x23, 1585:1040
    0x10: 'oxygen_drain_period',      # ticks per oxygen point, 1B7D:02A9
    0x12: 'fatigue_period',           # 07A4:02A6 (guess)
    0x14: 'collision_margin',         # added to model radius, 1B7D:1DBF
    0x16: 'damage_base',              # -> [0x257A]; damage = matrix x base, 0E4F:0040 / 1585:1D94
    0x18: 'animal_react_range',       # 03A5:1826
    0x1A: 'max_objects_carried',      # 102F:2506 (Plus de place dans l'inventaire)
    0x1C: 'max_weapons_carried',      # 102F:250F
    0x1E: 'unused_1e',
    0x20: 'stun_time_spherogel',      # weapon kind 1, 1585:1FA5..2029
    0x22: 'stun_time_needles',        # weapon kind 2 (sub-effect 0)
    0x24: 'stun_time_arachnopistol',  # weapon kind 4
    0x26: 'stun_time_etourdisseur',   # weapon kind 9
    0x28: 'stun_time_kind10',         # weapon kind 10
    0x2A: 'energy_bonus_on_load',     # added to energy stat at load, clamp 63, 0E4F:02E1
}


def decode_params(b):
    v = struct.unpack('<50h', b)
    out = {}
    for i, x in enumerate(v):
        name = PARAM_NAMES.get(i * 2)
        if name is None:
            if x == 0:
                continue
            name = 'p_off%02X' % (i * 2)
        out[name] = x
    return out


ITEM_CLASSES = {0: 'object', 1: 'weapon', 3: 'armour', 4: 'detector'}
WEAPON_KINDS = {1: 'Spherogel', 2: 'Lance-aiguilles', 3: 'Lance-gaz', 4: 'Arachnopistol', 5: 'Fusil a fusion',
                6: 'Lance-flammes', 7: 'Grenade', 8: 'Mine', 9: 'Etourdisseur', 10: '(sonic?)', 11: '(npc only)',
                12: 'Laser leger', 13: 'Laser lourd', 14: 'Fusil Gauss'}
ARMOUR_KINDS = {1: 'antichoc', 2: 'antigaz', 3: 'antison', 4: '(row 4)', 5: 'antifeu', 6: 'antilaser', 7: '(row 7)'}
OBJECT_KINDS = {1: 'traceur (radar beacon)', 2: 'oxygen', 3: 'psycho', 4: 'recharge', 5: 'thermal regulator',
                6: 'sets [0xE28]', 8: 'key', 9: 'badge', 10: 'exit badge', 11: 'access card', 12: 'access card',
                13: 'access card', 14: 'access card', 15: 'access card', 16: 'access card', 17: 'access card',
                20: 'pass', 21: 'steak (meat)'}


def decode_item(r, msgs, w3):
    cls, wobj, name, snd, kind = struct.unpack_from('<HHHHH', r, 0)
    charge, carried, param = r[10], r[11], r[12]
    base = cls - 10 if cls >= 10 else cls
    it = {'class': cls, 'class_name': ITEM_CLASSES.get(base, '?%d' % base), 'held_by_npc': cls >= 10,
          'world_obj': wobj, 'name_str': name,
          'name': 'Steak' if wobj == 0 else (msgs[name] if name < len(msgs) else '?'),
          'sound': snd, 'kind': kind,
          'kind_name': {1: WEAPON_KINDS, 3: ARMOUR_KINDS, 0: OBJECT_KINDS}.get(base, {}).get(kind, ''),
          'charge': charge, 'in_player_inventory': carried, 'param': param, 'pad_d': r[13]}
    if w3 is not None and wobj and wobj < len(w3.obj):
        o = w3.obj[wobj]
        it['object_ref'] = 'obj#%d %s id=%d' % (wobj, o['model'], o['id'])
        it['pos'] = o['pos']
    return it


def decode_zone_weight(r):
    return {'zone_id': s16(r, 0), 'weight': r[2], 'pad': r[3]}


def decode_e(r, w3):
    e = {'e0_animal_0c': r[0], 'behaviour_mode': r[1],
         'part1_obj': u16(r, 2), 'part2_obj': u16(r, 4), 'part3_obj': u16(r, 6)}
    if w3 is not None and w3.obj:
        e['models'] = [w3.obj[i]['model'] if i < len(w3.obj) else '?'
                       for i in (e['part1_obj'], e['part2_obj'], e['part3_obj'])]
    return e


def decode_f(r, w3):
    f = {'part_obj': u16(r, 0), 'value': s16(r, 2)}
    if w3 is not None and w3.obj and f['part_obj'] < len(w3.obj):
        f['model'] = w3.obj[f['part_obj']]['model']
    return f


def decode_g(r):
    return {'race_obj': u16(r, 0), 'satiety': r[2], 'aggressiveness': r[3], 'attack_kind': r[4], 'pad': r[5]}


def decode_h(r, msgs):
    h = {'name_str': u16(r, 0), 'min_id': u16(r, 2), 'max_id': u16(r, 4), 'flags': r[6],
         'bg_colour': r[7], 'blip_colour': r[8], 'pad': r[9]}
    h['name'] = msgs[h['name_str']] if 0 < h['name_str'] < len(msgs) else ''
    return h


# 46-byte NPC record (far ptr [0x2d78], count [0x2d7c]); main users: AI 1585:0042, damage 1585:1EC9,
# dialogue 17E4:2917, hover/HUD 0A2F:1577 / 12CE:24BB.  (name, fmt, offset, note)
ENTITY_SPEC = [
    ('obj_index', 'H', 0x00, '3DW object index (world+0 pointer array); body/position of the NPC'),
    ('colour', 'B', 0x02, 'EGA colour of the body model (shows 2 while alerted)'),
    ('dialogue_char', 'B', 0x03, 'speaker id for DLG text records; selects talking head FIGUR*.STL'),
    ('name_str', 'B', 0x04, 'index into message table (NPC type name)'),
    ('armour_class', 'B', 0x05, 'row of the 8x14 damage-multiplier matrix (file header)'),
    ('hp', 'B', 0x06, 'current life, 0 = dead'),
    ('hp_max', 'B', 0x07, 'regeneration cap'),
    ('rt_saved_heading', 'h', 0x08, 'runtime: heading saved while patrol track is suspended'),
    ('rt_saved_orient', '18s', 0x0A, 'runtime: copy of object orientation (+0x1B..+0x2C)'),
    ('rt_target_heading', 'h', 0x1C, 'runtime: heading being turned to (0..359)'),
    ('rt_stun_timer', 'h', 0x1E, 'runtime: ticks frozen (stun weapons); cleared at load'),
    ('rt_engaged', 'B', 0x20, 'runtime: 1 = patrol track suspended, reacting to player'),
    ('aggression', 'B', 0x21, 'mood A 0..10; 10 = attacks, refuses to talk'),
    ('weapon_type', 'B', 0x22, '0 = unarmed; projectile kind and damage-matrix column'),
    ('rt_fire_cooldown', 'B', 0x23, 'runtime: ticks until next shot (reset to params.npc_fire_cooldown)'),
    ('weapon_damage', 'B', 0x24, 'base damage per shot (x matrix multiplier)'),
    ('aim_tolerance', 'B', 0x25, 'fires only if |heading-target| < this (degrees)'),
    ('regen_rate', 'B', 0x26, 'each tick random(18) < value -> hp+1'),
    ('move_speed', 'B', 0x27, 'walk speed (step = dir*speed>>14)'),
    ('rt_talk_count', 'B', 0x28, 'runtime: conversations held; 0 = first meeting; cleared at load'),
    ('fear', 'B', 0x29, 'mood P 0..10; 10 = flees, refuses to talk'),
    ('ai_state', 'B', 0x2A, '0 idle/patrol, 1 attack, 2-9 walk, 10 turn, 20 flee, 21-29, 30 avoid-turn'),
    ('held_item', 'B', 0x2B, 'item-table index carried/sold/given, 99 = none; dropped on death'),
    ('unused_2c', 'B', 0x2C, 'always 0, never referenced'),
]
AI_STATES = {0: 'idle/patrol', 1: 'attack', 10: 'turning', 20: 'flee', 30: 'avoid-turn'}
FIGUR_FILES = {1: 'FIGURD', 2: 'FIGURC', 3: 'FIGURB', 4: 'FIGURJ', 5: 'FIGURK', 6: 'FIGURL', 7: 'FIGURM',
               9: 'FIGURL', 10: 'FIGURM', 11: 'FIGURK', 12: 'FIGURL', 13: 'FIGURM'}


def decode_entity(r, msgs, w3):
    e = {}
    for name, fmt, off, _ in ENTITY_SPEC:
        v = struct.unpack_from('<' + fmt, r, off)[0]
        e[name] = v.hex(' ') if isinstance(v, bytes) else v
    if len(r) > 0x2D:
        e['pad_2d'] = r[0x2D]
    e['name'] = msgs[e['name_str']] if e['name_str'] < len(msgs) else '?'
    e['talking_head'] = FIGUR_FILES.get(e['dialogue_char'], 'FIGUR') + '.STL'
    e['hostile_at_start'] = e['aggression'] >= 10
    e['flees_at_start'] = e['fear'] >= 10
    ref = w3.ref(-e['obj_index']) if w3 is not None else None
    if ref:
        e['object_ref'] = ref
    if w3 is not None and w3.obj and e['obj_index'] < len(w3.obj):
        e['pos'] = w3.obj[e['obj_index']]['pos']
    return e




# ---- output -------------------------------------------------------------------------------------

def write_outputs(res):
    base = os.path.join(OUT, os.path.splitext(res['file'])[0])
    lst = res.pop('_listing')
    with open(base + '_entities.json', 'w', encoding='utf-8') as f:
        json.dump(res, f, ensure_ascii=False, indent=1)
    with open(base + '_script.txt', 'w', encoding='utf-8') as f:
        f.write('\n'.join(lst) + '\n')
    with open(base + '_summary.csv', 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f)
        w.writerow(['kind', 'index', 'name', 'ref', 'x', 'y', 'z', 'details'])
        for e in res['entities']:
            x, y, z = e.get('pos', ('', '', ''))
            w.writerow(['npc', e['index'], e.get('name', ''), e.get('object_ref', ''), x, y, z,
                        summarize(e, ('index', 'name', 'object_ref', 'raw', 'pos') + RUNTIME_KEYS)])
        for it in res['items']:
            x, y, z = it.get('pos', ('', '', ''))
            w.writerow(['item', it['index'], it.get('name', ''), it.get('object_ref', ''), x, y, z,
                        summarize(it, ('index', 'name', 'object_ref', 'raw', 'pos', 'pad_d'))])
        for t in res['triggers']:
            w.writerow(['trigger', t['index'], t['event'], t.get('key_meaning', t['key']), '', '', '',
                        'param=%d%s; %s' % (t['param'], ' (%s)' % t['param_meaning'] if 'param_meaning' in t else '',
                                            ' | '.join(t['script']))])


RUNTIME_KEYS = ('rt_saved_heading', 'rt_saved_orient', 'rt_target_heading', 'rt_stun_timer', 'rt_engaged',
                'rt_fire_cooldown', 'rt_talk_count', 'unused_2c', 'pad_2d')


def summarize(d, skip):
    return '; '.join('%s=%s' % (k, v) for k, v in d.items() if k not in skip)


def main(argv):
    files = argv[1:] or sorted(f for f in os.listdir(SRC) if f.startswith('MONDE') and f.endswith('.DAT'))
    os.makedirs(OUT, exist_ok=True)
    for f in files:
        path = f if os.path.isabs(f) or os.path.exists(f) else os.path.join(SRC, f)
        res = parse(path)
        write_outputs(res)
        print('%-12s %-38s entities=%-3d items=%-3d triggers=%-3d script=%d bytes' % (
            res['file'], res['layout'], len(res['entities']), res['n_items'], len(res['triggers']), res['script_bytes']))


if __name__ == '__main__':
    main(sys.argv)
