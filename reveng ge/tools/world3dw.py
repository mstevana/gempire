#!/usr/bin/env python3
"""Galactic Empire (Coktel Vision 1990) .3DW world converter.

Usage:  python world3dw.py [MONDE1B.3DW ...]      (default: the three B worlds)

Outputs (reveng ge/assets/worlds/):
  MONDE{n}.json      every section of the file, decoded (see reveng ge/docs/format_3dw.md)
  MONDE{n}_map.png   top-down map (X to the right, +Z up), zones, labels
  MONDE{n}.obj/.mtl  all instances placed in world space (OBJ axes: x, -y, -z;
                     i.e. the original Y-down right-handed frame rotated 180 deg about X,
                     so nothing is mirrored and +Y is up)

Format was reverse-engineered from EMPIRE.EXE loader 2953:00F2 (see docs).
"""
import json, math, os, struct, sys

RE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MODELS = os.path.join(RE, 'extracted', 'models', 'DATA')
OUT = os.path.join(RE, 'assets', 'worlds')

EGA = [0x000000, 0x0000AA, 0x00AA00, 0x00AAAA, 0xAA0000, 0xAA00AA, 0xAA5500, 0xAAAAAA,
       0x555555, 0x5555FF, 0x55FF55, 0x55FFFF, 0xFF5555, 0xFF55FF, 0xFFFF55, 0xFFFFFF]

# extra-data size of the in-memory "node" per instance type (2953:07E6 jump table)
NODE_SIZE = {0: 0x2d, 1: 0x13, 2: 0x15, 3: 0x0a}
TYPE_NAME = {0: 'matrix', 1: 'fixed', 2: 'yaw', 3: 'static_yaw'}

# behaviour-script opcodes (interpreter 2A8E:03A0, dispatch table cs:12A0, 35 entries)
OPCODES = {
    0x01: 'set_velocity(a,b,c)', 0x02: 'set_spin(a,b,c)', 0x03: 'translate(a,b,c)',
    0x04: 'wait(d)', 0x05: 'rotate_rel(a,b,c)', 0x06: 'rotate_abs(a,b,c)',
    0x07: 'goto(label d)', 0x08: 'label(d)', 0x09: 'stop_self',
    0x0a: 'start_actors(id d)', 0x0b: 'stop_actors(id d)', 0x0c: 'set_pos(a,b,c)',
    0x0d: 'hide_self', 0x0e: 'show_self', 0x0f: 'set_forward_speed(a)',  # 0D clears / 0E sets the visible bit 0x8000 (2A8E:07D1, 07DD)
    0x10: 'set_velocity_timed(a,b,c,d)', 0x11: 'set_param_2c(a,b,c)',
    0x13: 'loop_begin(count d)', 0x14: 'loop_end', 0x15: 'move_forward(a)',
    0x16: 'reset_to_initial_pose', 0x17: 'event(d)', 0x18: 'if_condition(d)',
    0x19: 'morph_step(d)', 0x1a: 'if_morph_direction_changed', 0x1b: 'morph_auto(d)',
    0x1c: 'morph_setup(model of id a -> model of id b)', 0x1d: 'morph_frame(d)',
    0x1e: 'hide_id(d)', 0x1f: 'show_id(d)',
    0x20: 'if_self_enters_box(d)', 0x21: 'if_self_leaves_box(d)',
    0x22: 'if_player_enters_box(d)', 0x23: 'if_player_leaves_box(d)',
    0x24: 'halt_morph(d)', 0xff: 'end(restart)',
}


class Reader:
    def __init__(self, d):
        self.d, self.p = d, 0

    def u8(self):
        v = self.d[self.p]; self.p += 1; return v

    def u16(self):
        v = struct.unpack_from('<H', self.d, self.p)[0]; self.p += 2; return v

    def s16(self):
        v = struct.unpack_from('<h', self.d, self.p)[0]; self.p += 2; return v

    def s32(self):
        v = struct.unpack_from('<i', self.d, self.p)[0]; self.p += 4; return v

    def raw(self, n):
        v = self.d[self.p:self.p + n]; self.p += n; return v


def parse_3dw(data):
    r = Reader(data)
    w = {}
    w['version'] = r.u16()
    if w['version'] != 10:
        raise ValueError('not a v10 .3DW')
    # --- section 1: behaviour scripts (linked list at world+0x24) ---
    scripts = []
    if r.u8():
        while True:
            sid = r.s16(); nbytes = r.u16()
            ins = []
            for _ in range(nbytes // 15):
                op, a, b, c, dd = struct.unpack_from('<Biiih', data, r.p); r.p += 15
                ins.append({'op': op, 'name': OPCODES.get(op, 'op_%02x' % op),
                            'a': a, 'b': b, 'c': c, 'd': dd})
            r.p += nbytes % 15
            more = r.u8()
            scripts.append({'id': sid, 'bind': ('object_index %d' % -sid) if sid <= 0 else 'object_id %d' % sid,
                            'code': ins})
            if more != 0xFF:
                break
    w['scripts'] = scripts
    # --- section 2: header words ---
    h = [r.s16() for _ in range(10)]
    w['header'] = {
        'view_range': h[0],          # world+0x28 -> [0x5f7]/[0x5fe]; culling margin, HUD-adjustable 30..999
        'w2A': h[1],                 # world+0x2A (EMPIRE.EXE overrides with 500)
        'w2C': h[2],                 # world+0x2C (overridden with 5)
        'w2E': h[3],                 # world+0x2E (overridden with 4)
        'w30': h[4],                 # world+0x30 (overridden with 4)
        'w32': h[5],                 # world+0x32 (overridden with 1)
        'w34': h[6],                 # world+0x34 (overridden with 4)
        'colour_38': h[7],           # world+0x38 EGA colour index used by palette fade (1B7D:1700)
        'colour_36': h[8],           # world+0x36 EGA colour index used by palette fade (1B7D:159D)
        'w3A': h[9],                 # world+0x3A
    }
    nobj = r.u16()
    w['header']['w3C'] = r.s16()     # world+0x3C (overwritten with 0x80 after the .DAT is loaded)
    # --- section 3: model name table (13-byte DOS names, terminated by a 0 byte + 1 pad byte) ---
    names = []
    while True:
        if data[r.p] == 0:
            r.p += 2
            break
        names.append(r.raw(13).split(b'\0')[0].decode('latin1'))
    w['models'] = names
    # --- section 4: instances ---
    objs = []
    for i in range(nobj):
        o = {'index': i}
        mi = r.u16()
        o['model_index'] = mi
        o['model'] = names[mi]
        o['editor_byte'] = r.u8()    # read and discarded by the loader
        o['flags'] = r.u8()          # bit0: private (non-shared) model copy
        o['type'] = r.u8()
        o['type_name'] = TYPE_NAME.get(o['type'], '?')
        o['id'] = r.s16()            # world+0x14[i]; script binding / .DAT object id
        o['pos'] = [r.s32(), r.s32(), r.s32()]
        if o['type'] == 0:
            o['matrix'] = [[r.s16() for _ in range(3)] for _ in range(3)]
            o['angles'] = [r.s16() for _ in range(3)]
        elif o['type'] in (2, 3):
            o['yaw'] = r.s16()
        objs.append(o)
    w['objects'] = objs
    # --- section 5: 3D boxes (world+0x08, 0x22-byte records) used by script ops 0x20-0x23 ---
    n = r.u16(); pre = list(r.raw(n)); boxes = []
    for i in range(n):
        v = struct.unpack_from('<6iBBhhhh', data, r.p); r.p += 34
        boxes.append({'min': list(v[0:3]), 'max': list(v[3:6]), 'disabled': v[6] == 0xFF,
                      'b19': v[7], 'w1A': v[8], 'w1C': v[9], 'attach_object': v[10], 'id': v[11],
                      'prefix_byte': pre[i]})
    w['boxes'] = boxes
    w['editor_path'] = r.raw(64).replace(b'\0', b' ').decode('latin1').strip()   # skipped by loader
    # --- section 6: 2D zones (world+0x0C, 0x13-byte records) ---
    n = r.u16(); pre = list(r.raw(n)); zones = []
    for i in range(n):
        x1, z1, x2, z2, zid, extra = struct.unpack_from('<4ihB', data, r.p); r.p += 19
        zones.append({'x1': x1, 'z1': z1, 'x2': x2, 'z2': z2, 'id': zid, 'extra_byte': extra,
                      'prefix_byte': pre[i]})
    w['zones'] = zones
    # --- section 7: world+0x10, 0x1B-byte records (unused in the shipped worlds) ---
    n = r.u16(); pre = list(r.raw(n)); recs = []
    for i in range(n):
        v = struct.unpack_from('<6ihB', data, r.p); r.p += 27
        recs.append({'v': list(v[:6]), 'id': v[6], 'extra_byte': v[7], 'prefix_byte': pre[i]})
    w['section7'] = recs
    # --- section 8: world+0x3E polylines (unused in the shipped worlds) ---
    n = r.u16(); ab = [(r.u8(), r.u8()) for _ in range(n)]; polys = []
    for cnt, tag in ab:
        pts = struct.unpack_from('<%di' % (2 * cnt), data, r.p); r.p += 8 * cnt
        polys.append({'tag': tag, 'points': [list(pts[k:k + 2]) for k in range(0, len(pts), 2)]})
    w['polylines'] = polys
    w['_consumed'] = r.p
    w['_size'] = len(data)
    return w


def yaw_matrix(deg):
    """Matrix the engine builds for a yaw (2953:0004): 90 -> m02=+1, m20=-1."""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[c, 0, s], [0, 1, 0], [-s, 0, c]]


def object_matrix(o):
    if o['type'] == 0:
        return [[v / 16384.0 for v in row] for row in o['matrix']]
    if o['type'] in (2, 3):
        return yaw_matrix(o['yaw'])
    return [[1, 0, 0], [0, 1, 0], [0, 0, 1]]


def to_world(v, m, pos):
    """world = M * v + pos (column vector).

    Evidence: script op 0x15 'move_forward' (2A8E:0999) and the forward-speed update
    (2A8E:1089) advance an object along (m02, m12, m22), i.e. M * (0,0,1) is the object's
    forward axis.  (The unreferenced vertex-bake helper 2EF9:000D uses v * M, so this is
    the one convention not fully proven - see docs.)"""
    x, y, z = v
    return (m[0][0] * x + m[0][1] * y + m[0][2] * z + pos[0],
            m[1][0] * x + m[1][1] * y + m[1][2] * z + pos[1],
            m[2][0] * x + m[2][1] * y + m[2][2] * z + pos[2])


_model_cache = {}


def load_model(name):
    if name in _model_cache:
        return _model_cache[name]
    path = os.path.join(MODELS, name)
    m = None
    if os.path.exists(path):
        d = open(path, 'rb').read()
        h = struct.unpack_from('<10h', d, 0)
        nv, nf = h[2], h[3]
        p = 20
        V = [struct.unpack_from('<3h', d, p + 6 * i) for i in range(nv)]
        p += 6 * nv
        F = []
        for i in range(nf):
            n = struct.unpack_from('<h', d, p)[0]
            idx = [d[p + 2 + k] for k in range(max(0, min(n, 4)))]
            F.append((idx, d[p + 11] & 15))
            p += 12
        m = {'header': list(h), 'V': V, 'F': F}
    _model_cache[name] = m
    return m


# models that are only structure (not labelled on the map)
STRUCTURE = {'MURINVIS.3D', 'LIEN.3D', 'FILASER.3D', 'FILASER1.3D', 'MURH.3D', 'FILROUGE.3D'}


def draw_map(w, png):
    from PIL import Image, ImageDraw, ImageFont
    pts = []
    geo = []
    for o in w['objects']:
        m = load_model(o['model'])
        M = object_matrix(o)
        if m is None:
            continue
        wv = [to_world(v, M, o['pos']) for v in m['V']]
        for idx, col in m['F']:
            if any(k >= len(wv) for k in idx) or not idx:
                continue
            poly = [(wv[k][0], wv[k][2]) for k in idx]
            top = min(wv[k][1] for k in idx)      # smallest y = highest (Y down)
            geo.append((top, poly, col, o))
            pts += poly
    for z in w['zones']:
        pts += [(z['x1'], z['z1']), (z['x2'], z['z2'])]
    xs = [p[0] for p in pts]; zs = [p[1] for p in pts]
    minx, maxx, minz, maxz = min(xs), max(xs), min(zs), max(zs)
    size = 2400
    margin = 60
    sc = (size - 2 * margin) / max(maxx - minx, maxz - minz)
    W = int((maxx - minx) * sc) + 2 * margin
    H = int((maxz - minz) * sc) + 2 * margin
    img = Image.new('RGB', (W, H), (18, 18, 24))
    dr = ImageDraw.Draw(img, 'RGBA')

    def P(x, z):  # +Z up on the image
        return (margin + (x - minx) * sc, H - margin - (z - minz) * sc)

    try:
        font = ImageFont.truetype('arial.ttf', 15)
        small = ImageFont.truetype('arial.ttf', 11)
    except Exception:
        font = small = ImageFont.load_default()
    # grid every 250 units
    g0 = int(math.floor(minx / 250) * 250)
    for gx in range(g0, int(maxx) + 250, 250):
        dr.line([P(gx, minz), P(gx, maxz)], fill=(40, 40, 50), width=1)
        dr.text(P(gx, minz), str(gx), fill=(90, 90, 110), font=small)
    g0 = int(math.floor(minz / 250) * 250)
    for gz in range(g0, int(maxz) + 250, 250):
        dr.line([P(minx, gz), P(maxx, gz)], fill=(40, 40, 50), width=1)
        dr.text(P(minx, gz), str(gz), fill=(90, 90, 110), font=small)
    # zones
    for z in w['zones']:
        a, b = P(z['x1'], z['z2']), P(z['x2'], z['z1'])
        dr.rectangle([a, b], outline=(255, 200, 0, 160), width=2)
        dr.text((a[0] + 3, a[1] + 2), 'zone %d' % z['id'], fill=(255, 200, 0), font=small)
    # geometry: lowest first
    geo.sort(key=lambda g: -g[0])
    for top, poly, col, o in geo:
        c = EGA[col]
        rgb = ((c >> 16) & 255, (c >> 8) & 255, c & 255)
        sp = [P(*q) for q in poly]
        if o['model'] == 'MURINVIS.3D':
            dr.line(sp + [sp[0]], fill=(150, 150, 150, 120), width=1)
        elif len(sp) >= 3:
            dr.polygon(sp, fill=rgb + (230,), outline=(0, 0, 0, 160))
        else:
            dr.line(sp, fill=rgb + (255,), width=2)
    # labels
    for o in w['objects']:
        x, z = P(o['pos'][0], o['pos'][2])
        if o['index'] == 0:
            dr.ellipse([x - 7, z - 7, x + 7, z + 7], outline=(255, 255, 255), width=3)
            dr.text((x + 9, z - 8), 'START (obj 0)', fill=(255, 255, 255), font=font)
            continue
        if o['model'] in STRUCTURE:
            continue
        dr.ellipse([x - 2, z - 2, x + 2, z + 2], fill=(255, 255, 255))
        lbl = '%s #%d' % (o['model'][:-3], o['id'])
        dr.text((x + 4, z - 6), lbl, fill=(255, 255, 255, 210), font=small)
    dr.text((10, 8), '%s  %d objects   X ->, +Z up   (grid 250)' % (w['_name'], len(w['objects'])),
            fill=(255, 255, 255), font=font)
    img.save(png)


def write_obj(w, objpath):
    base = os.path.splitext(os.path.basename(objpath))[0]
    mtl = base + '.mtl'
    with open(os.path.join(os.path.dirname(objpath), mtl), 'w') as f:
        for i, c in enumerate(EGA):
            f.write('newmtl c%d\nKd %.3f %.3f %.3f\n' % (i, ((c >> 16) & 255) / 255, ((c >> 8) & 255) / 255,
                                                         (c & 255) / 255))
    out = ['# %s  (x, -y, -z of the original Y-down frame)\nmtllib %s\n' % (w['_name'], mtl)]
    vbase = 1
    for o in w['objects']:
        m = load_model(o['model'])
        if m is None or o['index'] == 0:
            continue
        M = object_matrix(o)
        out.append('o %03d_%s_id%d\n' % (o['index'], o['model'][:-3], o['id']))
        for v in m['V']:
            x, y, z = to_world(v, M, o['pos'])
            out.append('v %g %g %g\n' % (x, -y, -z))
        cur = None
        for idx, col in m['F']:
            if not idx or any(k >= len(m['V']) for k in idx):
                continue
            if col != cur:
                out.append('usemtl c%d\n' % col); cur = col
            # (x,-y,-z) is a proper rotation, so winding is preserved
            out.append(('l' if len(idx) == 2 else 'f') + ''.join(' %d' % (vbase + k) for k in idx) + '\n')
        vbase += len(m['V'])
    open(objpath, 'w').write(''.join(out))


def main(argv):
    files = argv or [os.path.join(RE, 'extracted', 'EMPIRE', 'MONDE%dB.3DW' % n) for n in (1, 2, 4)]
    os.makedirs(OUT, exist_ok=True)
    for fn in files:
        data = open(fn, 'rb').read()
        w = parse_3dw(data)
        stem = os.path.basename(fn).upper().split('.')[0]      # MONDE1B
        name = stem[:-1] if stem.endswith('B') else stem       # MONDE1
        w['_name'] = name
        w['_source'] = os.path.basename(fn)
        missing = sorted({o['model'] for o in w['objects'] if load_model(o['model']) is None})
        w['_missing_models'] = missing
        json.dump(w, open(os.path.join(OUT, name + '.json'), 'w'), indent=1)
        draw_map(w, os.path.join(OUT, name + '_map.png'))
        write_obj(w, os.path.join(OUT, name + '.obj'))
        print('%s: %d scripts, %d models, %d objects, %d boxes, %d zones, consumed %d/%d bytes, missing %s'
              % (name, len(w['scripts']), len(w['models']), len(w['objects']), len(w['boxes']),
                 len(w['zones']), w['_consumed'], w['_size'], missing))


if __name__ == '__main__':
    main(sys.argv[1:])
