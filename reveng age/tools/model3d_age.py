#!/usr/bin/env python3
"""AGE (Advanced Galactic Empire, 1991) .3D / .3DB models -> OBJ + MTL, preview sheet, stats.

Usage:  python model3d_age.py [palette.CLT]      (default palette: extracted/WORLD/JOUR_1.CLT)

Inputs : reveng age/extracted/models/DATA/*.3D (DATA.STL), extracted/INTRO/*.3D, extracted/WORLD/*.3DB
Outputs: reveng age/assets/models/<NAME>.obj (3DB files as <NAME>_3DB.obj), vga.mtl,
         _models.txt (per-model stats, sprite parameters), reveng age/assets/models_sheet.png

Polygon models use the GE .3D layout (version word 5 instead of 3, 8-byte groups whose 4th word
is a per-group distance cut-off, VGA colour bytes).  Sprite models (nVerts = -1) have no geometry;
their LOD table is listed in _models.txt and they are drawn as a labelled box on the sheet.
OBJ axes: (x, -y, -z) of the Y-down original (180 deg about X), as in the GE converter.
"""
import glob, math, os, struct, sys

RE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXT = os.path.join(RE, 'extracted')
OUT = os.path.join(RE, 'assets', 'models')


def load_palette(path):
    raw = open(path, 'rb').read()
    return [tuple(min(255, c * 4 + c // 16) for c in raw[3 * i:3 * i + 3]) for i in range(256)]


def face_index(col):
    """Palette index used for display: 0..15 flat; >= 16 = gradient ramp (col & 0xF0)+shade (show shade 4)."""
    return col if col < 16 else (col & 0xF0) + 4


def parse(path):
    d = open(path, 'rb').read()
    h = list(struct.unpack_from('<10h', d, 0))
    m = {'path': path, 'header': h, 'size': len(d)}
    if h[2] == -1:
        w = struct.unpack_from('<19h', d, 6)
        m['sprite'] = {
            'dist': list(w[0:4]) + list(w[10:14]),       # model +0x02..+0x08, +0x16..+0x1C
            'frame': list(w[4:8]) + list(w[14:18]),      # model +0x0A..+0x10, +0x1E..+0x24
            'radius': w[8], 'lod': w[9], 'w26': w[18],   # +0x12 (cull radius), +0x14 (draw limit), +0x26
            'sheet': d[44:58].split(b'\0')[0].decode('latin1')}
        return m
    nv, nf, ng = h[2], h[3], h[4]
    p = 20
    m['V'] = [struct.unpack_from('<3h', d, p + 6 * i) for i in range(nv)]; p += 6 * nv
    m['F'] = []
    for i in range(nf):
        n = struct.unpack_from('<h', d, p)[0]
        m['F'].append(([d[p + 2 + k] for k in range(max(0, min(n, 4)))], d[p + 10], d[p + 11])); p += 12
    m['G'] = [struct.unpack_from('<4h', d, p + 8 * g) for g in range(ng)]
    m['exact'] = (p + 8 * ng == len(d))
    return m


def write_obj(m, name):
    out = ['# %s  header %s\nmtllib vga.mtl\n' % (name, m['header'])]
    for x, y, z in m['V']:
        out.append('v %d %d %d\n' % (x, -y, -z))
    cur = None
    for idx, flag, col in m['F']:
        if not idx or any(k >= len(m['V']) for k in idx):
            continue
        mat = 'p%d' % face_index(col)
        if mat != cur:
            out.append('usemtl %s\n' % mat); cur = mat
        out.append(('l' if len(idx) == 2 else 'f') + ''.join(' %d' % (k + 1) for k in idx) + '\n')
    open(os.path.join(OUT, name + '.obj'), 'w').write(''.join(out))


def render(dr, m, box, pal, font):
    x0, y0, x1, y1 = box
    if 'sprite' in m:
        s = m['sprite']
        dr.rectangle([x0 + 8, y0 + 8, x1 - 8, y1 - 24], outline=(120, 255, 120))
        dr.text((x0 + 12, y0 + 12), 'sprite\n%s\nframes %s' % (s['sheet'], [f for f in s['frame'] if f >= 0][:4]),
                fill=(120, 255, 120), font=font)
        return
    if not m['V']:
        return
    a, b = math.radians(35), math.radians(25)
    ca, sa, cb, sb = math.cos(a), math.sin(a), math.cos(b), math.sin(b)

    def proj(v):
        x, y, z = v[0], -v[1], -v[2]
        x, z = x * ca - z * sa, x * sa + z * ca
        y, z = y * cb - z * sb, y * sb + z * cb
        return x, y, z
    P = [proj(v) for v in m['V']]
    xs = [p[0] for p in P]; ys = [p[1] for p in P]
    sc = min((x1 - x0 - 16) / max(max(xs) - min(xs), 1), (y1 - y0 - 36) / max(max(ys) - min(ys), 1))
    cx = (x0 + x1) / 2 - (max(xs) + min(xs)) / 2 * sc
    cy = (y0 + y1 - 20) / 2 + (max(ys) + min(ys)) / 2 * sc
    faces = []
    for idx, flag, col in m['F']:
        if not idx or any(k >= len(P) for k in idx):
            continue
        faces.append((sum(P[k][2] for k in idx) / len(idx), idx, col))
    faces.sort(key=lambda f: -f[0])
    for _, idx, col in faces:
        pts = [(cx + P[k][0] * sc, cy - P[k][1] * sc) for k in idx]
        rgb = pal[face_index(col)]
        if len(pts) >= 3:
            dr.polygon(pts, fill=rgb, outline=(0, 0, 0))
        else:
            dr.line(pts, fill=rgb, width=2)


def main(argv):
    from PIL import Image, ImageDraw, ImageFont
    palpath = argv[0] if argv else os.path.join(EXT, 'WORLD', 'JOUR_1.CLT')
    pal = load_palette(palpath)
    os.makedirs(OUT, exist_ok=True)
    items = []
    seen = set()
    for f in sorted(glob.glob(os.path.join(EXT, 'models', 'DATA', '*.3D'))) + sorted(glob.glob(os.path.join(EXT, 'INTRO', '*.3D'))):
        n = os.path.basename(f).upper()[:-3]
        if n in seen:
            continue
        seen.add(n); items.append((n, parse(f)))
    for f in sorted(glob.glob(os.path.join(EXT, 'WORLD', '*.3DB'))):
        items.append((os.path.basename(f).upper()[:-4] + '_3DB', parse(f)))
    with open(os.path.join(OUT, 'vga.mtl'), 'w') as fo:
        fo.write('# palette %s; p<i> = VGA palette index i (gradient faces shown with ramp shade 4)\n' % os.path.basename(palpath))
        for i, (r, g, b) in enumerate(pal):
            fo.write('newmtl p%d\nKd %.3f %.3f %.3f\n' % (i, r / 255, g / 255, b / 255))
    info = []
    for n, m in items:
        if 'sprite' in m:
            s = m['sprite']
            info.append('%-12s sprite sheet=%-7s radius=%d lod=%d w26=%d  dist->frame %s' % (
                n, s['sheet'], s['radius'], s['lod'], s['w26'],
                ' '.join('%d:%d' % (dd, fr) for dd, fr in zip(s['dist'], s['frame']))))
            continue
        write_obj(m, n)
        cols = sorted({c for _, _, c in m['F']}); flags = sorted({fl for _, fl, _ in m['F']})
        info.append('%-12s v=%3d f=%3d g=%2d hdr[5..9]=%s colours=%s faceflags=%s groupcut=%s%s' % (
            n, len(m['V']), len(m['F']), len(m['G']), m['header'][5:10], cols, flags,
            [g[3] for g in m['G'] if g[3] != -1], '' if m['exact'] else ' (size mismatch)'))
    open(os.path.join(OUT, '_models.txt'), 'w').write('\n'.join(info) + '\n')
    cols_n = 12; cw, ch = 170, 150
    rows = (len(items) + cols_n - 1) // cols_n
    img = Image.new('RGB', (cols_n * cw, rows * ch), (24, 24, 30))
    dr = ImageDraw.Draw(img)
    try:
        font = ImageFont.truetype('arial.ttf', 11)
    except Exception:
        font = ImageFont.load_default()
    for i, (n, m) in enumerate(items):
        x, y = (i % cols_n) * cw, (i // cols_n) * ch
        render(dr, m, (x, y, x + cw, y + ch), pal, font)
        dr.text((x + 4, y + ch - 16), n, fill=(255, 255, 255), font=font)
    img.save(os.path.join(RE, 'assets', 'models_sheet.png'))
    print('models: %d polygon, %d sprite' % (sum('sprite' not in m for _, m in items), sum('sprite' in m for _, m in items)))


if __name__ == '__main__':
    main(sys.argv[1:])
