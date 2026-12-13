"""AGE export: levels (M<p>_<nn>.DAT + string files + ALL.DAT), the 75-opcode table, the travel graph,
story variables and dialogue (DIALOG?.DAG). Called by export_age.py (steps `levels`, `dialogue`).

Level JSON = GE `MONDE<n><v>_entities.json` schema where the concept is shared (triggers with key / event /
event_code / param / script_offset / script listing, script_code_hex, entities, items, sounds, messages), plus
the AGE tables. encode_level() / encode_all() rebuild the original bytes from the JSON (validate_export.py).
"""
import glob, json, os, struct, sys
from export_age import (OUT, EXT, ROOT, GAME, LANGS, ext, out, wjson, rjson, level_name)
import level_dat as LD
LD.EXTERN_SUB.update({7: 'npc[a].mode(+22)=b', 8: 'npc[a].mode=b after dialogue', 9: 'clock[0x96F]=a',
                       10: 'freeze_player=a', 11: 'reload_sprite_sheet(str a)', 12: 'hide_dead_npcs_and_creatures'})

LANG_ORDER = ['A', 'B', 'C', 'D', 'E']

# ------------------------------------------------------------------------------------------------ opcodes
# status: known = handler read and effect clear; partial = effect read, purpose/units not fully traced;
# unknown = handler not understood; error = "Fichier PGM error" stub (fatal if executed).
OPDOC = {
    0x00: ('END', 'known', 'end of script'),
    0x02: ('MSG', 'known', 'show level string b on the message line (0 = clear), 0FA4:081B'),
    0x03: ('SOUND', 'known', 'play sound b (b>0x7F -> 0x100-b music-driver FX; <100 level list, >=100 ALL.DAT list; '
                             '0 = stop), count, rate; plays only if the SOUND_SRC object is visible/drawn; lower '
                             'priority digit does not interrupt (031F:0004). GE: 5 operand bytes, source inline'),
    0x04: ('ZONE_OFF', 'known', 'zone id += 100 (0 = current zone)'),
    0x05: ('ZONE_ON', 'known', 'zone id -= 100'),
    0x06: ('ZONE_FIRE', 'known', 'raise zone_contact on every zone with that id (unused in the data)'),
    0x07: ('ACTION', 'known', 'raise action(obj, code)'),
    0x08: ('WAIT', 'known', 'busy wait w ms (21A9:0FB9); 0 = flush input (unused in the data)'),
    0x09: ('STAT_ADD', 'known', 'player stat word [0x204+2i] += v, HUD redraw (0A2D:0008)'),
    0x0A: ('STAT_SUB', 'known', 'player stat -= v'),
    0x0B: ('STAT_SET', 'known', 'player stat = v'),
    0x0C: ('CALL', 'known', 'run the first label trigger with key = label'),
    0x0E: ('HIT', 'known', 'raise hit(obj, kind) (unused in the data)'),
    0x11: ('FX', 'known', 'object FX bit/val on self (1631:0936); 4 LRU FX slots'),
    0x12: ('FX_OBJ', 'known', 'object FX bit/val on obj'),
    0x13: ('X_REDRAW', 'error', 'GE REDRAW removed; error stub, skip length 0'),
    0x14: ('EXTERN', 'known', 'sub-function w (1..12, see extern table); 4/5 change level and stop the script'),
    0x16: ('ITEM_PUT', 'known', 'global item -> inventory; an NPC holding it loses it; its object is hidden here'),
    0x17: ('ITEM_TAKE', 'known', 'item out of the inventory/hand slots (action 0x55 first), object shown at the player'),
    0x18: ('MOVE_SELF', 'known', 'position of self (s32 BE coordinates; unused in the data)'),
    0x19: ('MOVE', 'known', 'position of obj; obj 1 (player) also moves the camera (07B9:0DD6)'),
    0x1C: ('ACTOR_START', 'known', 'start the behaviour actor of obj (1DEE:1A21 cmd 3)'),
    0x1D: ('ACTOR_STOP', 'known', 'stop the actor (cmd 2), +0x56 = -1'),
    0x1E: ('ACTOR_GOTO', 'known', 'jump the behaviour script of obj to label b'),
    0x1F: ('SOLID_ON', 'known', 'object becomes solid ([0x18F2+i] = 1, rasterised into the grid 0600:0283)'),
    0x20: ('SOLID_OFF', 'known', 'object not solid'),
    0x21: ('ACTOR_FWD', 'known', 'actor +0x62 = +1 (play forward)'),
    0x22: ('ACTOR_REV', 'known', 'actor +0x62 = -1 (play backward)'),
    0x23: ('SET_VAR', 'known', 'object var +0xA = (old & 0x80) | v'),
    0x24: ('IF_VAR', 'known', 'skip next instruction unless var == v; x<0 object var (low 7 bits), x>0 global '
                              'var [0x24EB+x] (GE: x>0 = object id)'),
    0x25: ('SKIP', 'known', 'skip n instructions (operand-length table cs:2AAE)'),
    0x26: ('IF_YESNO', 'known', 'wait for Y/J/O/S (yes) or N (no), Enter = yes, Esc = no; skip next unless answer == want'),
    0x27: ('MOVE_NEAR_PLAYER', 'known', 'object index (>=0, else "CLOSE : numero positif") placed at the player '
                                        'position + (dx,dy,dz) (1CC8); unused in the data'),
    0x2B: ('SET_FLAG80', 'known', 'object +0xA bit 7 = on (1BF8); bit 7 is kept by SET_VAR'),
    0x2C: ('NPC_GIVE', 'known', 'npc.held_item (+0x23) = item; the item leaves the inventory without a drop (1E0B)'),
    0x2D: ('MOVE_TO_OBJ', 'known', 'object index (>=0, else "MOVE_OBJ : numero positif") gets the position of src '
                                   '(0 = self) (1AD6)'),
    0x2E: ('PALETTE', 'partial', 'idx 0..15: set palette entry to (r,g,b) and remember it at [0x24BA] (night dims '
                                 'entries 4..14 from it); idx<0: add (r,g,b) to base colour -idx-1; 20: restore the '
                                 'saved palette; 21/22: sky/ground flash colour for DAC 0xE0-0xEF/0xF0-0xFF (0xFF = '
                                 'off), saved in saves (1ED1). Exact use of the 5th operand byte not traced'),
    0x30: ('STASH', 'known', 'confiscate inventory items first..last into the stash [0x2890] (max 50) (20CB)'),
    0x31: ('UNSTASH', 'known', 'give the stashed items back (2811)'),
    0x32: ('X_32', 'error', 'error stub, skip length 2'),
    0x33: ('ANIM_START', 'known', '2D overlay animation seq (ANI layer) start; flags 1 loop, 2 then start seq link, '
                                  '4 draw while stopped, 8 CALL label link at the end (21B5, sequencer 0357:06D4)'),
    0x34: ('ANIM_SET', 'known', 'set flags/link of a running seq without restarting (21B5)'),
    0x35: ('ANIM_STOP', 'known', 'stop seq (2250)'),
    0x36: ('ANIM_RESUME', 'known', 'resume seq (226F)'),
    0x37: ('HOTSPOT', 'known', 'enable (1) / disable 2D hotspot rectangle i: sign of its x2 (22B4)'),
    0x38: ('SOUND_SRC', 'known', 'source object of the next SOUND ([0x18D8]); unused in the data'),
    0x39: ('SOUND_LOAD', 'known', 'preload sample (031F:00D7)'),
    0x3A: ('SOUND_FREE', 'known', 'free sample (031F:01CF)'),
    0x3B: ('PICTURE', 'known', 'load the picture named by level string str (0 = default DS:24AA) and copy its rows '
                               '0..h-1 to rows y..y+h-1 of the world sprite-sheet surface world+0x5E (2524:088F); '
                               'used to swap creature/NPC sprite bands (1H*/1B* at y 68/69 and 134/135) and whole '
                               'sheets (1MOND1/1MOND2 at y 0); with CUT y -= 0x44 (275E)'),
    0x3C: ('VIEW_MODE', 'partial', '[0x2832] = 0/1/2, switches the 3D view off/on (0BE3:05CD / 057C); saved. The '
                                   'difference between 1 and 2 is not traced'),
    0x3D: ('X_3D', 'error', 'error stub, skip length 1'),
    0x3E: ('SET_ENTRY', 'known', 're-entry code [0x25DA]: action fired on WORLD (-999) when a cached level is '
                                 're-entered, before 89/88 (23CD)'),
    0x3F: ('SAY', 'known', 'queue DIALOG<L>.DAG record id; plays while the player stays within radius (|dx|+|dz|) of '
                           'the queueing position; queue of 10 (23DC, 0FA4:1021)'),
    0x40: ('SAY_CLEAR', 'known', 'empty the dialogue queue (2650)'),
    0x41: ('SET_GVAR', 'known', 'global var n (1..100, [0x24EB+n]) = v (1AB7)'),
    0x42: ('CALL_VAR', 'known', 'CALL label (var(x) + base): a switch on a variable (25D2)'),
    0x43: ('INC_VAR', 'known', 'x<0 object var ++, x>0 global var ++ (2483)'),
    0x44: ('SET_CLICK_ACTION', 'known', '[0x254A] = var(x) + 50 (same handler as 0x42, 1631:2619): the action code '
                                        'sent by 2D object clicks (default 99, 0357:06BC)'),
    0x45: ('SET_GLOBAL_TIMERS', 'known', '[0x280C] = v: enables the key-0 AT (near_repeat) triggers; saved (2475)'),
    0x46: ('AFTER', 'known', 'one-shot CALL label after n frames (list of 10, "Trop de AFTER") (265E)'),
    0x47: ('NOP', 'known', 'no operation (shares the END-of-instruction exit 2A9F but continues)'),
    0x48: ('ACTOR_ATTACH', 'partial', 'actors of obj: +0x5E = v (0 -> -1); 1 sets [0x1B1] = player carried by the '
                                      'actor (lifts, vehicles); leaving state 1 calls 07B9:269B (24FD)'),
    0x4A: ('AFTER2', 'partial', 'one-shot CALL label after t units of the clock [0x268E] (list of 10, "Trop de '
                                'AFTER2"); the unit of [0x268E] is not traced (26CC)'),
}
for _op in (0x01, 0x0D, 0x0F, 0x10, 0x15, 0x1A, 0x1B, 0x28, 0x29, 0x2A, 0x2F, 0x49):
    OPDOC[_op] = ('X_%02X' % _op, 'error', 'error stub "Fichier PGM error. %d" (2A8B); the number is an event code '
                  'in the trigger table, never an instruction')

EXTERN_DOC = {   # jump table cs:3D15 (12 words, read from EMPIRE.bin): sub -> handler
    1: ('npc_fire_period', 'known', 'NPC[a] +0x1B (fire period) = b (399E)'),
    2: ('npc_sway', 'known', 'NPC[a] +0x16 (sway/move parameter) = b (39B6)'),
    3: ('end_game', 'known', '[0x245C] = -2: leave the game loop (3A28); unused in the data'),
    4: ('goto_level_cached', 'known', 'go to level (a, b) after caching the current level in SAVED.GAM; ignored '
                                      'while dead; stops the script (3A31)'),
    5: ('goto_level', 'known', 'go to level (a, b) without caching; stops the script (3A54)'),
    6: ('set_gvar_plus1', 'known', 'global var[a+1] = b (3A77)'),
    7: ('npc_mode', 'known', 'NPC[a].mode (+0x22, 0 hostile / 1 friendly moving / 2 friendly static) = b now (3A10)'),
    8: ('npc_mode_after_dialogue', 'known', 'NPC[a].mode = b once the dialogue queue is empty; immediate if the mode '
                                            'is 0; one pending change ([0x25BC]/[0x24EA]), a previous one is applied '
                                            'first (39CE, applied at 0FA4:11D3)'),
    9: ('set_clock', 'known', 'time of day [0x96F] = a (0..359, 3A84)'),
    10: ('freeze_player', 'known', '[0x863] = a: 1 = player keys/HUD (07B9:13CA) and movement (07B9:04CB) are '
                                   'skipped (cut-scenes; also set on death 14D0:0498), 0 = control back (3A8D)'),
    11: ('reload_sprite_sheet', 'partial', 'free the world sprite sheet surface [0x25C6] and its RXY [0x40E6], load '
                                           'the sheet named by level string a (0 = default DS:24AA) (3B8B); unused '
                                           'in the data'),
    12: ('hide_dead', 'known', 'hide every dead NPC and dead creature (hp = 0) (3A96)'),
}

ACTION_CODES = {99: 'fresh entry (high detail) / use', 98: 'fresh entry (low detail)', 89: 'restored entry (high)',
                88: 'restored entry (low)', 97: 'near', 84: 'switched on', 85: 'switched off', 95: 'restored (state 2)',
                0x4D: 'communication (F6 twice on a Being)', 70: '2D view start', 1: 'player event 1', 2: 'player event 2',
                0x46: '2D right click', 0x54: 'item activated', 0x55: 'item deactivated', 0x61: 'bump', 0: 'any'}
EVENT_PARAM = {0x01: 'unused (w4 = object filter: -1 player, 0 any)', 0x0F: 'damage kind (0 = any)',
               0x10: 'action code (0 = any)', 0x15: 'item event (1 taken, 2 dropped, 3 used...)'}

PARAM_NAMES = {0x0A: 'reach_range', 0x0C: 'npc_stop_distance', 0x0E: 'npc_fire_range', 0x10: 'oxygen_drain_period',
               0x14: 'bump_margin', 0x16: 'screen_drain_factor', 0x18: 'npc_wake_range', 0x1A: 'inventory_capacity',
               0x20: 'stun_time_spherogel', 0x22: 'stun_time_kind2', 0x24: 'stun_time_kind4',
               0x26: 'stun_time_stunner', 0x28: 'stun_time_kind10', 0x2A: 'combat_dose_bonus_on_load',
               0x2C: 'p2C', 0x2E: 'p2E', 0x32: 'repeater_cadence', 0x34: 'p34_player', 0x36: 'p36_player'}

ITEM_CLASS = {0: 'object', 1: 'weapon', 2: 'weapon2', 4: 'detector', 10: 'object (held by NPC)',
              11: 'weapon (held by NPC)', 12: 'weapon2 (held by NPC)', 14: 'detector (held by NPC)'}


def vm_tables():
    d = open(os.path.join(ROOT, 'exe', 'EMPIRE.bin'), 'rb').read()
    b = 0x1631 * 16
    return list(struct.unpack_from('<75H', d, b + 0x2B44))


def disasm(code):
    """-> [(pc, op, args, length)] linear sweep (LD.disassemble asserts the cs:2AAE lengths)."""
    res = []
    for pc, op, args in LD.disassemble(code):
        res.append((pc, op, args))
    return res


def strings(name, L):
    return LD.strings_file(ext('WORLD', '%s%s.DAT' % (name, L)))


def strings_exact(path):
    d = open(path, 'rb').read()
    n = struct.unpack_from('<H', d)[0]; p = 2; o = []
    for _ in range(n):
        e = d.index(b'\0', p); o.append(d[p:e].decode('cp850')); p = e + 1
    return o, p, len(d)


def encode_strings(lst, trailing=b''):
    b = bytearray(struct.pack('<H', len(lst)))
    for s in lst:
        b += s.encode('cp850') + b'\0'
    return bytes(b) + trailing


# ------------------------------------------------------------------------------------------------ ALL.DAT
def parse_all_exact():
    d = open(ext('WORLD', 'ALL.DAT'), 'rb').read()
    nsnd, nitems = struct.unpack_from('<HH', d, 0); p = 4
    gs = {L: strings_exact(ext('WORLD', 'ALL_%s.DAT' % L))[0] for L in LANG_ORDER}
    objcat = rjson(out('worlds', 'obj_catalogue.json'))['by_index']
    items = []
    for i in range(nitems):
        r = d[p:p + 22]; p += 22
        w = struct.unpack('<11h', r)
        it = {'index': i, 'world_obj': w[0], 'name_str': r[2],
              'names': {L: gs[L][r[2]] if r[2] < len(gs[L]) else None for L in LANG_ORDER},
              'class': r[3], 'class_name': ITEM_CLASS.get(r[3], '?'), 'held_by_npc': r[3] >= 10,
              'sound': r[4], 'kind': r[5], 'inventory_slot': r[6], 'charge': r[7], 'in_player_inventory': r[8],
              'f09': r[9], 'f0A': w[5], 'damage': w[6], 'home_level': w[7], 'home_level_name': level_name(w[7]),
              'home_obj': w[8], 'obj_catalogue_index': w[9],
              'model': objcat[w[9]] if 0 <= w[9] < len(objcat) else None, 'level': w[10], 'raw': r.hex()}
        items.append(it)
    ranges = [list(struct.unpack_from('<2h', d, p + 4 * i)) for i in range(16)]; p += 64
    snd = []
    for _ in range(nsnd):
        e = d.index(b'\0', p); snd.append(d[p:e].decode('cp850')); p = e + 1
    assert p == len(d)
    return {'game': GAME, 'format': 'age-all-1', 'file': 'ALL.DAT', 'size': len(d),
            'item_fields': {'world_obj': '+00 runtime 3DW object index in the current level (-1 in the file)',
                            'name_str': '+02 ALL_<L> string', 'class': '+03 0 object, 1/2 weapon, 4 detector; +10 = '
                            'held by an NPC (as GE)', 'sound': '+04 sound number: 1/2 level list, 100 CLIK1, 101 EXPLO '
                            '(>=100 = ALL.DAT list)', 'kind': '+05 use code / damage type (passed as the action param '
                            'when used on an object; weapons: GE damage-type numbers)', 'inventory_slot': '+06 (0xFF)',
                            'charge': '+07 units / firing cost', 'in_player_inventory': '+08 set by ITEM_PUT, cleared by '
                            'ITEM_TAKE', 'f09': '+09 ? (0/1/3/7/19)', 'f0A': '+0A ?', 'damage': '+0C damage amount '
                            '(grenade 500, mine 1000, guns 1..10)', 'home_level': '+0E level code where it starts',
                            'home_obj': '+10 3DW object index of its NULOS placeholder in that level',
                            'obj_catalogue_index': '+12 OBJ.3DW object index -> model', 'level': '+14 level code '
                            'where it is now (shown only if = current level)'},
            'items': items,
            'id_ranges': {'raw': ranges, 'note': 'entry 0 = (0, survival-drain period of the radar); entries 1..15 = '
                          'model-id ranges marked 0x4000 at load and drawn in radar colour k (1DEE:0000)'},
            'sounds': snd, 'messages': gs}


def encode_all(a):
    b = bytearray(struct.pack('<HH', len(a['sounds']), len(a['items'])))
    for it in a['items']:
        b += bytes.fromhex(it['raw'])
    for r in a['id_ranges']['raw']:
        b += struct.pack('<2h', *r)
    for s in a['sounds']:
        b += s.encode('cp850') + b'\0'
    return bytes(b)


# ------------------------------------------------------------------------------------------------ levels
def objref_world(k, world):
    """GE-style key meaning: -n object index, >0 id (with AGE id folding), 0 self, -999 world, -1000-i hotspot."""
    if k == 0: return 'self'
    if k == -999: return 'world'
    if k in (12345, -12345): return 'player (12345)'
    if k <= -1000: return '2D hotspot %d' % (-k - 1000)
    if k < 0:
        i = -k
        if world and i < len(world['objects']):
            o = world['objects'][i]
            return 'obj#%d %s id=%d @%s' % (i, o['model'], o['id'], o['pos'])
        return 'obj#%d' % i
    fold = {88: 'any NPC (ids 31..99)', 999: 'any creature (ids 2..30)', 800: 'ids 800..809'}
    if k in fold:
        return 'id %d = %s' % (k, fold[k])
    if world:
        objs = [o for o in world['objects'] if o['id'] == k]
        if objs:
            return 'id %d: %d obj (%s)' % (k, len(objs), ','.join(sorted({o['model'] for o in objs})))
    return 'id %d' % k


_REACH = {}


def block_of(ins, start):
    """Instructions reachable from start (in address order): END stops a path, IF_VAR / IF_YESNO may skip the
    next instruction (so an END right after an IF can be skipped), SKIP n jumps over n instructions."""
    key = (id(ins), start)
    if key in _REACH:
        return _REACH[key]
    index = {pc: i for i, (pc, _, _) in enumerate(ins)}
    seen, todo = set(), [index[start]]
    while todo:
        i = todo.pop()
        if i in seen or i >= len(ins):
            continue
        seen.add(i)
        pc, op, a = ins[i]
        if op == 0:
            continue
        if op in (0x24, 0x26):
            todo += [i + 1, i + 2]
        elif op == 0x25:
            todo.append(i + 1 + a[0])
        elif op == 0x14 and a[0] in (4, 5):
            continue                                   # EXTERN 4/5 stop the script (1631:10BD..10CD)
        else:
            todo.append(i + 1)
    res = [ins[i] for i in sorted(seen)]
    _REACH[key] = res
    return res


def parse_level_exact(name, allj, worlds):
    d = open(ext('WORLD', name + '.DAT'), 'rb').read()
    msgs = {L: strings(name, L) for L in LANG_ORDER}
    lstrA = msgs['A']
    world = worlds.get(name)
    res = {'game': GAME, 'format': 'age-level-1', 'file': name + '.DAT', 'level': name, 'size': len(d),
           'planet': int(name[1]), 'sublevel': int(name[3:5]), 'level_code': int(name[1]) * 100 + int(name[3:5]),
           'header_bytes': [d[0], d[1]], 'kind': '3d' if d[0] == 0 else '2d',
           'view_height_2d': d[0] or None, 'world_json': name + '.json' if world else None}
    p = 2
    res['species_raw_hex'] = d[p:p + 0x1C0].hex()
    sp = []
    for i in range(32):
        r = d[p + 14 * i:p + 14 * i + 14]
        if any(r):
            ns = struct.unpack_from('<H', r, 0)[0]
            sp.append({'id': i, 'name_str': ns, 'names': {L: msgs[L][ns] if ns < len(msgs[L]) else None for L in LANG_ORDER},
                       'b02_speed': r[2], 'b03': r[3], 'hp': struct.unpack_from('<H', r, 4)[0], 'b06_attack_period': r[6],
                       'b07_attack_power': r[7], 'b08_attack_type': r[8], 'b09_protection': r[9],
                       'b0A_aggressive': r[10], 'b0B_anim': r[11], 'b0C_anim': r[12], 'b0D': r[13], 'raw': r.hex()})
    res['creature_species'] = sp
    p += 0x1C0
    res['segment_repeaters_raw'] = [list(struct.unpack_from('<4h', d, p + 8 * i)) for i in range(16)]
    res['segment_repeaters'] = [dict(zip(('obj', 'spacing_lowdetail', 'f4', 'spacing'), r))
                                for r in res['segment_repeaters_raw'] if r[0] != -1]
    p += 0x80
    n = struct.unpack_from('<H', d, p)[0]; res['list_a'] = list(struct.unpack_from('<%dh' % n, d, p + 2)); p += 2 + 2 * n
    n = struct.unpack_from('<H', d, p)[0]; res['list_b'] = list(struct.unpack_from('<%dh' % n, d, p + 2)); p += 2 + 2 * n
    res['horizon_word'] = struct.unpack_from('<h', d, p)[0]; p += 2
    res['params'] = list(struct.unpack_from('<50h', d, p)); p += 0x64
    res['params_named'] = {nm: res['params'][off // 2] for off, nm in sorted(PARAM_NAMES.items())}
    n = struct.unpack_from('<H', d, p)[0]; p += 2
    ents = []
    for i in range(n):
        r = d[p + 38 * i:p + 38 * i + 38]
        e = LD.decode_npc(r, lstrA)
        e = {'index': i, **{k: v for k, v in e.items() if k not in ('name', 'raw')}}
        e['names'] = {L: msgs[L][e['name_str']] if e['name_str'] < len(msgs[L]) else None for L in LANG_ORDER}
        e['protection'] = r[0x1E]
        e['attitude'] = {0: 'hostile', 1: 'friendly (moving)', 2: 'friendly (static)'}.get(e['mode'], '?')
        if world and e['obj_index'] < len(world['objects']):
            o = world['objects'][e['obj_index']]
            e['object_ref'] = 'obj#%d %s id=%d' % (e['obj_index'], o['model'], o['id'])
            e['model'] = o['model']; e['pos'] = o['pos']
        e['raw'] = r.hex()
        ents.append(e)
    res['entities'] = ents
    p += 38 * n
    nsnd = struct.unpack_from('<H', d, p)[0]; p += 2
    nt = struct.unpack_from('<H', d, p)[0]; p += 2
    trig_raw = []
    for i in range(nt):
        trig_raw.append(struct.unpack_from('<hhhBBH', d, p + 10 * i))
    p += 10 * nt
    L_ = struct.unpack_from('<H', d, p)[0]; code = d[p + 2:p + 2 + L_]; p += 2 + L_
    snd = []
    for _ in range(nsnd):
        e = d.index(b'\0', p); snd.append(d[p:e].decode('cp850')); p = e + 1
    assert p == len(d), (name, len(d) - p)
    res['sounds'] = snd
    ins = disasm(code)
    starts = {pc for pc, _, _ in ins}
    text = {pc: LD.fmt_ins(op, a, lstrA, snd, allj['sounds']) for pc, op, a in ins}
    trigs = []
    for i, (k, w2, w4, ev, prm, off) in enumerate(trig_raw):
        assert off in starts
        evn = LD.EVENTS.get(ev, ('?',))[0]
        if ev in (0x28, 0x29, 0x2A):
            km = ('obj#%d' % k + (' %s id=%d' % (world['objects'][k]['model'], world['objects'][k]['id'])
                                  if world and 0 < k < len(world['objects']) else '')) if k else 'global'
        elif ev in (0x10, 0x0F):
            km = objref_world(k, world)
        elif ev in (0x01, 0x1A, 0x1B):
            km = 'zone id %d' % k
        elif ev == 0x15:
            it = allj['items'][k] if 0 <= k < len(allj['items']) else None
            km = 'item %d %s' % (k, it['names']['A'] if it else '?')
        elif ev == 0x0D:
            km = 'label %d' % k
        else:
            km = 'code %d' % k
        if ev == 0x10:
            pm = ACTION_CODES.get(prm, 'action %d' % prm)
        else:
            pm = EVENT_PARAM.get(ev, '')
        trigs.append({'index': i, 'key': k, 'w2': w2, 'w4': w4, 'event': evn, 'event_code': ev, 'param': prm,
                      'script_offset': off, 'param_meaning': pm, 'key_meaning': km,
                      'w2_meaning': 'frames to count (EV) / reload (AT)' if ev in (0x28, 0x29) else '',
                      'w4_meaning': ('object filter (%s)' % ('player' if w4 == -1 else 'any' if w4 == 0 else
                                                             objref_world(w4, world))) if ev == 0x01 else
                                    ('counter' if ev in (0x28, 0x29) else ''),
                      'script': ['%04d  %s' % (pc, text[pc]) for pc, _, _ in block_of(ins, off)]})
    res['triggers'] = trigs
    res['script_bytes'] = L_
    res['script_code_hex'] = code.hex()
    res['disassembly'] = [{'pc': pc, 'op': op, 'mnemonic': OPDOC[op][0], 'args': a, 'text': text[pc]} for pc, op, a in ins]
    res['messages'] = msgs
    res['_consumed'] = p
    return res, ins


def encode_level(r):
    b = bytearray(bytes(r['header_bytes']))
    b += bytes.fromhex(r['species_raw_hex'])
    for x in r['segment_repeaters_raw']:
        b += struct.pack('<4h', *x)
    for lst in (r['list_a'], r['list_b']):
        b += struct.pack('<H', len(lst)) + struct.pack('<%dh' % len(lst), *lst)
    b += struct.pack('<h', r['horizon_word'])
    b += struct.pack('<50h', *r['params'])
    b += struct.pack('<H', len(r['entities']))
    for e in r['entities']:
        b += bytes.fromhex(e['raw'])
    b += struct.pack('<HH', len(r['sounds']), len(r['triggers']))
    for t in r['triggers']:
        b += struct.pack('<hhhBBH', t['key'], t['w2'], t['w4'], t['event_code'], t['param'], t['script_offset'])
    code = bytes.fromhex(r['script_code_hex'])
    b += struct.pack('<H', len(code)) + code
    for s in r['sounds']:
        b += s.encode('cp850') + b'\0'
    return bytes(b)


def listing_text(r):
    o = ['; %s (%s, %d bytes): %d entities, %d species, %d triggers, %d bytes of bytecode; strings: English (A)' % (
        r['file'], r['kind'], r['size'], len(r['entities']), len(r['creature_species']), len(r['triggers']),
        r['script_bytes'])]
    for e in r['entities']:
        o.append(';   NPC%-2d %s hp=%d %s held=%s name=%s' % (e['index'], e.get('object_ref', 'obj#%d' % e['obj_index']),
                                                         e['hp'], e['attitude'], e['held_item'], e['names']['A']))
    for s in r['creature_species']:
        o.append(';   species id%-2d hp=%-3d name=%s' % (s['id'], s['hp'], s['names']['A']))
    by = {}
    for t in r['triggers']:
        by.setdefault(t['script_offset'], []).append(t)
    for ins in r['disassembly']:
        for t in by.get(ins['pc'], []):
            o.append('')
            o.append('T%-3d on %s key=%d (%s) param=%d (%s)%s%s' % (
                t['index'], t['event'], t['key'], t['key_meaning'], t['param'], t['param_meaning'],
                ' w2=%d' % t['w2'] if t['w2'] else '', ' w4=%d (%s)' % (t['w4'], t['w4_meaning']) if t['w4'] else ''))
        o.append('  %04d  %s' % (ins['pc'], ins['text']))
    return '\n'.join(o) + '\n'


# ------------------------------------------------------------------------------------------------ travel / story
CALLERS = (0x0C, 0x46, 0x4A)          # CALL label, AFTER n label, AFTER2 t label


def entry_paths(level, ins, triggers, pc):
    """Triggers whose block (offset..END) contains pc, then, for label blocks, the triggers that CALL /
    AFTER / CALL_VAR into that label (one level up)."""
    own = []
    for t in triggers:
        blk = block_of(ins, t['script_offset'])
        if any(p == pc for p, _, _ in blk):
            own.append(t)
    res = []
    for t in own:
        e = {'trigger': t['index'], 'event': t['event'], 'key': t['key_meaning'], 'param': t['param_meaning'] or t['param']}
        if t['event_code'] == 0x0D:
            callers = []
            for u in triggers:
                for p2, op, a in block_of(ins, u['script_offset']):
                    lab = a[0] if op == 0x0C else a[1] if op in (0x46, 0x4A) else                         a[2] if op in (0x33, 0x34) and a[1] & 8 else None
                    if lab == t['key'] or (op == 0x42 and 0 <= t['key'] - a[1] < 50):
                        callers.append({'trigger': u['index'], 'event': u['event'], 'key': u['key_meaning'],
                                        'param': u['param_meaning'] or u['param'], 'via': '%04d' % p2})
                        break
            e['called_from'] = callers
        res.append(e)
    return res


def conditions_before(ins, start, pc):
    """IF_VAR / IF_YESNO / gvar tests in the block before pc (rough guard description)."""
    c = []
    for p, op, a in block_of(ins, start):
        if p >= pc:
            break
        if op in (0x24, 0x26):
            c.append((p, op, a))
    return c


def step_levels():
    allj = parse_all_exact()
    assert encode_all(allj) == open(ext('WORLD', 'ALL.DAT'), 'rb').read()
    wjson(out('levels', 'ALL.json'), allj)
    worlds = {}
    for p in glob.glob(out('worlds', 'M*.json')):
        n = os.path.basename(p)[:-5]
        worlds[n] = rjson(p)
    names = sorted(os.path.basename(f)[:-4] for f in glob.glob(ext('WORLD', 'M?_??.DAT')))
    jt = vm_tables()
    uses = {op: 0 for op in range(75)}
    travel, gvars, says = [], {}, {}
    summary = []
    for nm in names:
        r, ins = parse_level_exact(nm, allj, worlds)
        assert encode_level(r) == open(ext('WORLD', nm + '.DAT'), 'rb').read(), nm
        for L in LANG_ORDER:
            lst, p, size = strings_exact(ext('WORLD', '%s%s.DAT' % (nm, L)))
            r.setdefault('messages_trailing_bytes', {})[L] = size - p
        for pc, op, a in ins:
            uses[op] += 1
            if op == 0x14 and a[0] in (4, 5):
                tgt = level_name(a[1] * 100 + a[2])
                paths = entry_paths(nm, ins, r['triggers'], pc)
                conds = []
                for t in r['triggers']:
                    if any(p2 == pc for p2, _, _ in block_of(ins, t['script_offset'])):
                        conds += ['%04d %s' % (p2, LD.fmt_ins(o2, a2, r['messages']['A'], r['sounds'], allj['sounds']))
                                  for p2, o2, a2 in conditions_before(ins, t['script_offset'], pc)]
                travel.append({'from': nm, 'to': tgt, 'cache_current': a[0] == 4, 'pc': pc,
                               'entered_by': paths, 'guards': sorted(set(conds))})
            if op in (0x41, 0x24, 0x43, 0x42) and a[0] > 0:
                key = a[0]
                kind = {0x41: 'set', 0x24: 'test', 0x43: 'inc', 0x42: 'switch'}[op]
                gvars.setdefault(key, []).append({'level': nm, 'pc': pc, 'kind': kind,
                                                  'value': a[1] if op in (0x41, 0x24) else None})
            if op == 0x14 and a[0] == 6:
                gvars.setdefault(a[1] + 1, []).append({'level': nm, 'pc': pc, 'kind': 'set (EXTERN 6)', 'value': a[2]})
            if op == 0x3F:
                trig = [t['index'] for t in r['triggers'] if any(p2 == pc for p2, _, _ in block_of(ins, t['script_offset']))]
                says.setdefault(a[0], []).append({'level': nm, 'pc': pc, 'radius': a[1], 'triggers': trig})
        r['extern_calls'] = [{'pc': pc, 'sub': a[0], 'a': a[1], 'b': a[2], 'meaning': EXTERN_DOC.get(a[0], ('?',))[0]}
                             for pc, op, a in ins if op == 0x14]
        wjson(out('levels', nm + '.json'), r)
        open(out('levels', nm + '_script.txt'), 'w', encoding='utf-8').write(listing_text(r))
        summary.append('%s %s %5d B: %2d NPC, %3d triggers, %4d B code, %d instr' % (
            nm, r['kind'], r['size'], len(r['entities']), len(r['triggers']), r['script_bytes'], len(ins)))
    # opcode table
    ops = []
    for op in range(75):
        mn, st, sem = OPDOC[op]
        fmt = LD.OPS[op][1]
        ops.append({'op': op, 'hex': '0x%02X' % op, 'mnemonic': mn, 'operands': fmt, 'operand_bytes': LD.SKIPLEN[op],
                    'handler': '1631:%04X' % jt[op], 'status': st, 'semantics': sem, 'uses': uses[op],
                    'ge': ('new in AGE' if op >= 0x27 else 'GE numbering')})
    wjson(out('levels', 'opcodes.json'), {'game': GAME, 'format': 'age-vm-opcodes-1',
                                          'vm': '1631:0BBA, jump table cs:2B44 (75 words, read from EMPIRE.bin), '
                                                'skip lengths cs:2AAE; operands b=u8 c=s8 w=s16 LE L=s32 BIG-endian',
                                          'object_operand': '<0 = object index, >0 = every object with that id (folded: '
                                                            '31..99 -> 88, 2..30 -> 999, 800..809 -> 800), 0 = self',
                                          'opcodes': ops,
                                          'extern': [{'sub': k, 'name': v[0], 'status': v[1], 'semantics': v[2]}
                                                     for k, v in sorted(EXTERN_DOC.items())],
                                          'events': {('0x%02X' % k): {'name': v[0], 'trace': v[1], 'dispatcher': v[2]}
                                                     for k, v in LD.EVENTS.items()},
                                          'action_codes': {str(k): v for k, v in sorted(ACTION_CODES.items())}})
    # travel graph
    edges = {}
    for t in travel:
        edges.setdefault((t['from'], t['to']), []).append(t)
    graph = {'game': GAME, 'format': 'age-travel-1',
             'engine_edges': [{'from': '*', 'to': 'M9_00', 'how': 'survival stat [0x20A] reaches 0: "YOU\'RE DEAD!" '
                                                                 '15 frames, then M9_00 (14D0:044C..04D3)'},
                              {'from': 'M3_00', 'to': 'M1_00', 'how': 'Esc in the arrival scene (planet 3, 0357:0E4B)'},
                              {'from': 'start', 'to': 'M3_00', 'how': 'default start level W3 ([0x245C] = 3, 10C3:0030)'}],
             'edges': [{'from': a, 'to': b, 'count': len(v), 'cached': sorted({x['cache_current'] for x in v}),
                        'calls': v} for (a, b), v in sorted(edges.items())],
             'levels': names}
    wjson(out('levels', 'travel_graph.json'), graph)
    wjson(out('levels', 'story_vars.json'), {'game': GAME, 'note': 'global variables 1..100 ([0x24EB+n]): every SET_GVAR, '
                                                                   'IF_VAR, INC_VAR, CALL_VAR and EXTERN 6 on them',
                                             'gvars': {str(k): v for k, v in sorted(gvars.items())}})
    wjson(out('levels', 'say_refs.json'), {str(k): v for k, v in sorted(says.items())})
    # dot file
    with open(out('levels', 'travel_graph.dot'), 'w') as f:
        f.write('digraph age {\n  rankdir=LR;\n')
        for (a, b), v in sorted(edges.items()):
            f.write('  "%s" -> "%s" [label="%d%s"];\n' % (a, b, len(v), ' cache' if any(x['cache_current'] for x in v) else ''))
        f.write('  "*" -> "M9_00" [style=dashed,label="death"];\n}\n')
    print('levels: %d + ALL.DAT, %d items; %d instructions; travel edges %d\n  ' % (
        len(names), len(allj['items']), sum(uses.values()), len(edges)) + '\n  '.join(summary))


# ------------------------------------------------------------------------------------------------ dialogue
def step_dialogue():
    import dag
    says = rjson(out('levels', 'say_refs.json'))
    for L in LANG_ORDER:
        path = os.path.join(os.path.dirname(ROOT), 'original age', 'DIALOG%s.DAG' % L)
        n, recs = dag.parse(path)
        data = open(path, 'rb').read()
        covered = 2 + 8 * n + sum(r['length'] for r in recs) + sum(1 for r in recs if r['separator_ok']
                                                                     and r['offset'] + r['length'] < len(data))
        for r in recs:
            r['referenced_by'] = says.get(str(r['id']), [])
        doc = {'game': GAME, 'format': 'age-dag-1', 'file': os.path.basename(path), 'language': LANGS[L], 'letter': L,
               'count': n, 'size': len(data), 'bytes_accounted': covered,
               'engine': {'queue_opcode': 'SAY (0x3F) u16 id, u16 radius (1631:23DC)', 'queue_size': 10,
                          'line_time_ms': '3000 (+2000 if strlen > 48, +3000 in 2D scenes, -2000 on planet 3)',
                          'cancel': '|dx|+|dz| from the queueing position > radius (0FA4:1021)',
                          'speakers': {'npc': '0xAE..0xAF', 'computer': '0xC8..0xC7', 'computer_alert': '0xCB..0xCC'}},
               'records': recs}
        wjson(out('dialogue', 'DIALOG%s.json' % L), doc)
        print('dialogue %s: %d records, %d/%d bytes accounted' % (L, n, covered, len(data)))
