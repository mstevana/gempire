#!/usr/bin/env python3
"""Advanced Galactic Empire (Coktel Vision 1991) .3DW world converter (format version 14/15).

Usage:  python world3dw_age.py [file.3DW ...]   (default: every .3DW in reveng age/extracted/{WORLD,INTRO})

Outputs (reveng age/assets/worlds/):
  <NAME>.json      every section decoded (see reveng age/docs/format_3d.md)
  <NAME>_map.png   top-down map: X to the right, +Z up; model footprints, zones (yellow),
                   wall segments (red), ground polygons (cyan), camera keyframes (magenta)

Layout reverse-engineered from EMPIRE.EXE (AGE) loader 2D24:00FF; it is the GE v10 layout
(reveng ge/docs/format_3dw.md) with 16-byte script instructions, 20/28-byte zone/sec7 records
and three new trailing sections (segments, sequences, keyframes).  Derived from the GE tool
reveng ge/tools/world3dw.py (copied, not modified).
"""
import glob, json, math, os, struct, sys

RE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXT = os.path.join(RE, 'extracted')
MODELS = [os.path.join(EXT, 'models', 'DATA'), os.path.join(EXT, 'INTRO')]
OUT = os.path.join(RE, 'assets', 'worlds')

TYPE_NAME = {0: 'matrix', 1: 'fixed', 2: 'yaw', 3: 'static_yaw'}

# behaviour-script opcodes: dispatch table cs:2090 in segment 2ED1 (38 entries, handlers cs:20DC)
OPCODES = {
    0x01: 'set_velocity(a,b,c)', 0x03: 'translate(a,b,c)', 0x04: 'wait(d)',
    0x05: 'rotate_rel(a,b,c)', 0x06: 'rotate_abs(a,b,c)', 0x07: 'goto(label d)',
    0x08: 'label(d)', 0x09: 'stop_self', 0x0a: 'start_actors(id d)', 0x0b: 'stop_actors(id d)',
    0x0c: 'set_pos(a,b,c)', 0x0d: 'hide_self', 0x0e: 'show_self', 0x0f: 'set_forward_speed(a)',
    0x10: 'set_velocity_timed(a,b,c,d)', 0x11: 'set_angular_velocity(a,b,c)', 0x12: 'nop',
    0x13: 'loop_begin(count d)', 0x14: 'loop_end', 0x15: 'move_forward(a)',
    0x16: 'reset_to_initial_pose', 0x17: 'event(d)', 0x18: 'if_condition(d)',
    0x19: 'morph_step(d)', 0x1a: 'if_morph_direction_changed', 0x1b: 'morph_auto(d)',
    0x1c: 'morph_setup(a->b)', 0x1d: 'morph_frame(d)', 0x1e: 'show_id(d)', 0x1f: 'hide_id(d)',
    0x24: 'block_until_done(d)?', 0x25: 'set_actor_5E(d)', 0x26: 'clear_actor_5E',
    0x28: 'unsupported (fatal "Bad Seq")', 0x2b: 'play_sequence(a,b,c,d)?',
    0x2c: 'set_actor_64(id d = a)', 0x2d: 'call_2ED1_000B(a,b,c,d)', 0xff: 'end(restart)',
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

    def unpack(self, fmt):
        v = struct.unpack_from('<' + fmt, self.d, self.p); self.p += struct.calcsize('<' + fmt); return v

    def raw(self, n):
        v = self.d[self.p:self.p + n]; self.p += n; return v


def parse_3dw(data):
    r = Reader(data)
    w = {'version': r.u16()}
    if w['version'] not in (14, 15):                       # 2D24:0160 (else fatal -50)
        raise ValueError('not an AGE v14/15 .3DW')
    scripts = []
    if r.u8():                                             # 2D24:0180
        while True:
            sid = r.s16(); n = r.u16()                     # n = instruction COUNT (GE: byte count)
            code = []
            for _ in range(n):                             # 16-byte instruction (2D24:027D..0352)
                op, pad, a, b, c, dd = r.unpack('BBiiih')
                code.append({'op': op, 'name': OPCODES.get(op, 'op_%02x' % op), 'a': a, 'b': b, 'c': c, 'd': dd})
            scripts.append({'id': sid, 'bind': ('object_index %d' % -sid) if sid <= 0 else 'object_id %d' % sid,
                            'code': code})
            if r.u8() != 0xFF:
                break
    w['scripts'] = scripts
    h = [r.s16() for _ in range(10)]                       # world+0x28..0x3A (0x38 before 0x36), 2D24:03B1
    w['header'] = {'view_range_28': h[0], 'w2A': h[1], 'w2C': h[2], 'w2E': h[3], 'w30': h[4], 'w32': h[5],
                   'w34': h[6], 'w38': h[7], 'w36': h[8], 'pitch_3A': h[9]}
    nobj = r.u16()                                         # world+0x1C
    w['header']['focal_3C'] = r.s16()                      # world+0x3C
    names = []
    while True:                                            # 13-byte names, 2-byte terminator (2D24:058A)
        if data[r.p] == 0:
            r.p += 2; break
        names.append(r.raw(13).split(b'\0')[0].decode('latin1'))
    w['models'] = names
    objs = []
    for i in range(nobj):                                  # same record as GE (2D24:060C)
        o = {'index': i}
        mi = r.u16(); o['model_index'] = mi; o['model'] = names[mi]
        o['editor_byte'] = r.u8(); o['flags'] = r.u8(); o['type'] = r.u8()
        o['type_name'] = TYPE_NAME.get(o['type'], '?'); o['id'] = r.s16()
        o['pos'] = list(r.unpack('3i'))
        if o['type'] == 0:
            o['matrix'] = [list(r.unpack('3h')) for _ in range(3)]; o['angles'] = list(r.unpack('3h'))
        elif o['type'] in (2, 3):
            o['yaw'] = r.s16()
        objs.append(o)
    w['objects'] = objs
    n = r.u16(); pre = list(r.raw(n)); boxes = []          # world+0x08, 34 bytes (2D24:0CAC)
    for i in range(n):
        v = r.unpack('6iBBhhhh')
        boxes.append({'min': list(v[0:3]), 'max': list(v[3:6]), 'b18': v[6], 'b19': v[7], 'w1A': v[8],
                      'w1C': v[9], 'attach_object': v[10], 'id': v[11], 'prefix_byte': pre[i]})
    w['boxes'] = boxes
    w['editor_path'] = r.raw(64).split(b'\0')[0].decode('latin1')   # skipped (2D24:0E79)
    n = r.u16(); pre = list(r.raw(n)); zones = []          # world+0x0C, 20 bytes (GE 19) 2D24:0E87
    for i in range(n):
        x1, z1, x2, z2, zid, extra = r.unpack('4ihH')
        zones.append({'x1': x1, 'z1': z1, 'x2': x2, 'z2': z2, 'id': zid, 'extra_word': extra, 'prefix_byte': pre[i]})
    w['zones'] = zones
    n = r.u16(); pre = list(r.raw(n)); recs = []           # world+0x10, 28 bytes (GE 27) 2D24:0FAF
    for i in range(n):
        v = r.unpack('6ihH')
        recs.append({'v': list(v[:6]), 'id': v[6], 'extra_word': v[7], 'prefix_byte': pre[i]})
    w['section7'] = recs
    n = r.u16(); ab = [(r.u8(), r.u8()) for _ in range(n)]; polys = []   # world+0x3E (2D24:110D)
    for cnt, tag in ab:
        pts = r.unpack('%di' % (2 * cnt))
        polys.append({'tag': tag, 'points': [list(pts[k:k + 2]) for k in range(0, len(pts), 2)]})
    w['ground_polygons'] = polys
    n = r.u16(); pre = list(r.raw(n)); segs = []           # NEW world+0x54/+0x56/+0x5A (2D24:14F9)
    for i in range(n):
        x1, z1, x2, z2 = r.unpack('4i')
        segs.append({'tag': pre[i], 'x1': x1, 'z1': z1, 'x2': x2, 'z2': z2})
    w['segments'] = segs
    n = r.u16(); seqs = []                                 # NEW world+0x62/+0x66 (2D24:1648)
    for i in range(n):
        sid, first, cnt = r.unpack('3h')
        seqs.append({'id': sid, 'first_key': first, 'count': cnt})
    w['sequences'] = seqs
    n = r.u16(); keys = []                                 # NEW world+0x6A, 32 bytes (2D24:1716)
    for i in range(n):
        v = r.unpack('3i9hh')
        keys.append({'pos': list(v[0:3]), 'matrix': [list(v[3:6]), list(v[6:9]), list(v[9:12])], 'w1E': v[12]})
    w['keyframes'] = keys
    w['trailing_bytes'] = list(data[r.p:])                 # 4 bytes, not read by 2D24
    w['_consumed'] = r.p
    w['_size'] = len(data)
    return w


def yaw_matrix(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [[c, 0, s], [0, 1, 0], [-s, 0, c]]


def object_matrix(o):
    if o['type'] == 0:
        return [[v / 16384.0 for v in row] for row in o['matrix']]
    if o['type'] in (2, 3):
        return yaw_matrix(o['yaw'])
    return [[1, 0, 0], [0, 1, 0], [0, 0, 1]]


def to_world(v, m, pos):
    x, y, z = v
    return (m[0][0] * x + m[0][1] * y + m[0][2] * z + pos[0],
            m[1][0] * x + m[1][1] * y + m[1][2] * z + pos[1],
            m[2][0] * x + m[2][1] * y + m[2][2] * z + pos[2])


_cache = {}


def load_model(name):
    if name in _cache:
        return _cache[name]
    m = None
    for d in MODELS:
        path = os.path.join(d, name)
        if os.path.exists(path):
            data = open(path, 'rb').read()
            h = struct.unpack_from('<10h', data, 0)
            if h[2] == -1:                                 # sprite (billboard) model
                m = {'sprite': True, 'header': list(h)}
            else:
                p = 20
                V = [struct.unpack_from('<3h', data, p + 6 * i) for i in range(h[2])]
                p += 6 * h[2]
                F = []
                for i in range(h[3]):
                    n = struct.unpack_from('<h', data, p)[0]
                    F.append(([data[p + 2 + k] for k in range(max(0, min(n, 4)))], data[p + 11]))
                    p += 12
                m = {'sprite': False, 'V': V, 'F': F}
            break
    _cache[name] = m
    return m


def palette_for(name):
    n = name[1] if len(name) > 1 and name[1].isdigit() else '1'
    for cand in ('JOUR_%s.CLT' % n, 'JOUR_1.CLT'):
        p = os.path.join(EXT, 'WORLD', cand)
        if os.path.exists(p):
            raw = open(p, 'rb').read()
            return [tuple(min(255, c * 4 + c // 16) for c in raw[3 * i:3 * i + 3]) for i in range(256)], cand
    return [(i, i, i) for i in range(256)], None


def face_rgb(pal, col):
    # VGA: colours 0..15 are flat palette entries; colours >= 16 are 16-entry gradient ramps
    # (350F:04DF fills ramp base (col & 0xF0) + shade); show a mid shade of the ramp
    return pal[col] if col < 16 else pal[(col & 0xF0) + 4]


def draw_map(w, png, pal):
    from PIL import Image, ImageDraw, ImageFont
    pts, geo, sprites = [], [], []
    for o in w['objects']:
        m = load_model(o['model'])
        if o['index'] == 0 or m is None:
            continue
        if m['sprite']:
            sprites.append(o); pts.append((o['pos'][0], o['pos'][2])); continue
        M = object_matrix(o)
        wv = [to_world(v, M, o['pos']) for v in m['V']]
        for idx, col in m['F']:
            if not idx or any(k >= len(wv) for k in idx):
                continue
            poly = [(wv[k][0], wv[k][2]) for k in idx]
            geo.append((min(wv[k][1] for k in idx), poly, col, o)); pts += poly
    for z in w['zones']:
        pts += [(z['x1'], z['z1']), (z['x2'], z['z2'])]
    for s in w['segments']:
        pts += [(s['x1'], s['z1']), (s['x2'], s['z2'])]
    for pg in w['ground_polygons']:
        pts += [tuple(p) for p in pg['points']]
    for k in w['keyframes']:
        pts.append((k['pos'][0], k['pos'][2]))
    if not pts:
        pts = [(o['pos'][0], o['pos'][2]) for o in w['objects']] or [(0, 0)]
    xs = [p[0] for p in pts]; zs = [p[1] for p in pts]
    minx, maxx, minz, maxz = min(xs), max(xs), min(zs), max(zs)
    size, margin = 2400, 60
    sc = (size - 2 * margin) / max(maxx - minx, maxz - minz, 1)
    W = int((maxx - minx) * sc) + 2 * margin
    H = int((maxz - minz) * sc) + 2 * margin
    img = Image.new('RGB', (W, H), (18, 18, 24))
    dr = ImageDraw.Draw(img, 'RGBA')

    def P(x, z):
        return (margin + (x - minx) * sc, H - margin - (z - minz) * sc)

    try:
        font = ImageFont.truetype('arial.ttf', 15); small = ImageFont.truetype('arial.ttf', 11)
    except Exception:
        font = small = ImageFont.load_default()
    step = 250 if max(maxx - minx, maxz - minz) < 6000 else 1000
    for gx in range(int(math.floor(minx / step) * step), int(maxx) + step, step):
        dr.line([P(gx, minz), P(gx, maxz)], fill=(40, 40, 50), width=1)
        dr.text(P(gx, minz), str(gx), fill=(90, 90, 110), font=small)
    for gz in range(int(math.floor(minz / step) * step), int(maxz) + step, step):
        dr.line([P(minx, gz), P(maxx, gz)], fill=(40, 40, 50), width=1)
        dr.text(P(minx, gz), str(gz), fill=(90, 90, 110), font=small)
    for pg in w['ground_polygons']:
        sp = [P(*p) for p in pg['points']]
        if len(sp) >= 3:
            dr.polygon(sp, fill=(0, 120, 140, 60), outline=(0, 220, 255, 200))
        dr.text(sp[0], 'poly t%d' % pg['tag'], fill=(0, 220, 255), font=small)
    for z in w['zones']:
        a, b = P(z['x1'], z['z2']), P(z['x2'], z['z1'])
        dr.rectangle([a, b], outline=(255, 200, 0, 160), width=2)
        dr.text((a[0] + 3, a[1] + 2), 'zone %d' % z['id'], fill=(255, 200, 0), font=small)
    geo.sort(key=lambda g: -g[0])
    for top, poly, col, o in geo:
        sp = [P(*q) for q in poly]
        rgb = face_rgb(pal, col)
        if len(sp) >= 3:
            dr.polygon(sp, fill=rgb + (230,), outline=(0, 0, 0, 160))
        else:
            dr.line(sp, fill=rgb + (255,), width=2)
    for s in w['segments']:
        dr.line([P(s['x1'], s['z1']), P(s['x2'], s['z2'])], fill=(255, 60, 60, 230), width=3)
    for q in w['sequences']:
        kk = w['keyframes'][q['first_key']:q['first_key'] + q['count']]
        if kk:
            line = [P(k['pos'][0], k['pos'][2]) for k in kk]
            if len(line) > 1:
                dr.line(line, fill=(255, 0, 255, 200), width=2)
            for x, z in line:
                dr.ellipse([x - 3, z - 3, x + 3, z + 3], outline=(255, 0, 255))
            dr.text(line[0], 'seq %d' % q['id'], fill=(255, 120, 255), font=small)
    for o in sprites:
        x, z = P(o['pos'][0], o['pos'][2])
        dr.ellipse([x - 4, z - 4, x + 4, z + 4], fill=(120, 255, 120))
    for o in w['objects']:
        x, z = P(o['pos'][0], o['pos'][2])
        if o['index'] == 0:
            continue
        dr.ellipse([x - 2, z - 2, x + 2, z + 2], fill=(255, 255, 255))
        dr.text((x + 4, z - 6), '%s #%d' % (o['model'].rsplit('.', 1)[0], o['id']), fill=(255, 255, 255, 210), font=small)
    dr.text((10, 8), '%s  %d objects  X ->, +Z up (grid %d)  green dot = sprite model, red = wall segment, '
                     'cyan = ground polygon, magenta = camera sequence' % (w['_name'], len(w['objects']), step),
            fill=(255, 255, 255), font=font)
    img.save(png)


def main(argv):
    files = argv or sorted(glob.glob(os.path.join(EXT, 'WORLD', '*.3DW')) + glob.glob(os.path.join(EXT, 'INTRO', '*.3DW')))
    os.makedirs(OUT, exist_ok=True)
    for fn in files:
        w = parse_3dw(open(fn, 'rb').read())
        name = os.path.basename(fn).upper().split('.')[0]
        w['_name'] = name; w['_source'] = os.path.relpath(fn, EXT).replace(os.sep, '/')
        w['_missing_models'] = sorted({o['model'] for o in w['objects'] if load_model(o['model']) is None})
        w['_sprite_models'] = sorted({o['model'] for o in w['objects'] if (load_model(o['model']) or {}).get('sprite')})
        pal, palname = palette_for(name)
        w['_map_palette'] = palname
        json.dump(w, open(os.path.join(OUT, name + '.json'), 'w'), indent=1)
        draw_map(w, os.path.join(OUT, name + '_map.png'), pal)
        print('%s: v%d %d scripts, %d models, %d objects, %d zones, %d polys, %d segments, %d seqs/%d keys, '
              '%d/%d bytes (+%d trailing), missing %s' % (
                  name, w['version'], len(w['scripts']), len(w['models']), len(w['objects']), len(w['zones']),
                  len(w['ground_polygons']), len(w['segments']), len(w['sequences']), len(w['keyframes']),
                  w['_consumed'], w['_size'], len(w['trailing_bytes']), w['_missing_models']))


if __name__ == '__main__':
    main(sys.argv[1:])
