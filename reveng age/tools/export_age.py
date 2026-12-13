#!/usr/bin/env python3
"""Advanced Galactic Empire (AGE, Coktel Vision 1991): full export pipeline -> reveng age/export/.

This is the staging export for the combined GE/AGE remake. The output follows the GE export schemas
(reveng ge/tools/world3dw.py, monde_dat.py; remake/data/) wherever a concept is shared, so that the Godot
loaders can be shared with a per-game switch. Every difference is listed in docs/export_formats.md.

usage:  python tools/export_age.py [step ...]
steps:  models sprites palettes worlds levels dialogue rooms images docs sounds music video text previews
        (default: all, in that order; `previews` needs models/sprites/worlds first)
        install: copy the export into remake/games/age/data/ (tools/install_age_data.py; never part of the default)
Then:   python tools/validate_export.py

Inputs: reveng age/extracted/ (STK members), ../original age/ (DAG, IMD, ALL.ASK), exe/EMPIRE.bin (tables).
The original files are only read.
"""
import glob, hashlib, json, math, os, shutil, struct, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)                                     # reveng age/
EXT = os.path.join(ROOT, 'extracted')
ORIG = os.path.join(os.path.dirname(ROOT), 'original age')
GE_TOOLS = os.path.join(os.path.dirname(ROOT), 'reveng ge', 'tools')
OUT = os.path.join(ROOT, 'export')
sys.path.insert(0, HERE)
sys.path.insert(0, GE_TOOLS)

LANGS = {'A': 'en', 'B': 'fr', 'C': 'it', 'D': 'es', 'E': 'de'}
GAME = 'age'


# ------------------------------------------------------------------------------------------------ helpers
def out(*parts):
    p = os.path.join(OUT, *parts)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    return p


def wjson(path, obj, indent=1):
    with open(path, 'w', encoding='utf-8') as f:
        json.dump(obj, f, ensure_ascii=False, indent=indent)


def rjson(path):
    with open(path, encoding='utf-8') as f:
        return json.load(f)


def ext(*parts):
    return os.path.join(EXT, *parts)


def find(name):
    """First extracted member with this name (any archive)."""
    for d in ('WORLD', 'EMPIRE', 'INTRO', 'DOCS'):
        p = ext(d, name)
        if os.path.exists(p):
            return p
    return None


def clt6(path):
    d = open(path, 'rb').read()
    assert len(d) == 768, path
    return [tuple(d[3 * i + k] & 0x3F for k in range(3)) for i in range(256)]


def to8(c6):
    return (c6 * 255 + 31) // 63


def clt8(path):
    return [tuple(to8(c) for c in rgb) for rgb in clt6(path)]


def sha1(b):
    return hashlib.sha1(b).hexdigest()


def level_name(code):
    return 'M%d_%02d' % (code // 100, code % 100)


# ------------------------------------------------------------------------------------------------ models
HDR_NAMES = ['magic', 'version', 'n_verts', 'n_faces', 'n_groups', 'radius', 'lod_switch_depth',
             'draw_limit', 'lod_group', 'flags']


def gradient_of(flag, colour):
    """VGA face fill (350F:07FB): colour < 16 flat; >= 16 vertical gradient on ramp colour & 0xF0,
    mode = high nibble of the face flag (350F:04DF)."""
    if colour < 16:
        return None
    hi = flag & 0xF0
    mode = {0x00: 'row_div2', 0xC0: 'row_div4', 0x40: 'reverse'}.get(hi, 'pingpong')
    return {'ramp_base': colour & 0xF0, 'mode': mode, 'flag_high_nibble': hi}


def parse_model(data):
    """Exact parse of an AGE .3D/.3DB file (polygon v5 or sprite). Returns a JSON-able dict that
    encode_model() turns back into the same bytes."""
    h = list(struct.unpack_from('<10h', data, 0))
    m = {'header': h}
    if h[2] == -1:                                                 # sprite model, 31D2:00B2..022B
        assert len(data) == 58, len(data)
        w = struct.unpack_from('<19h', data, 6)
        sheet_raw = data[44:58]
        m.update({'kind': 'sprite', 'size': len(data),
                  'sprite': {'slots': [{'dist': d, 'frame': f} for d, f in
                                       zip(list(w[0:4]) + list(w[10:14]), list(w[4:8]) + list(w[14:18]))],
                             'radius': w[8], 'draw_limit': w[9], 'w26': w[18],
                             'sheet': sheet_raw.split(b'\0')[0].decode('latin1'),
                             'sheet_raw_hex': sheet_raw.hex()}})
        m['_consumed'] = 58
        return m
    nv, nf, ng = h[2], h[3], h[4]
    p = 20
    V = [list(struct.unpack_from('<3h', data, p + 6 * i)) for i in range(nv)]
    p += 6 * nv
    F = []
    for i in range(nf):
        n = struct.unpack_from('<H', data, p)[0]
        idx4 = list(data[p + 2:p + 6]); scratch = list(data[p + 6:p + 10]); flag = data[p + 10]; col = data[p + 11]
        F.append({'n': n, 'idx': idx4[:min(n, 4)], 'idx4': idx4, 'scratch': scratch, 'flag': flag, 'colour': col,
                  'sidedness': flag & 3, 'gradient': gradient_of(flag, col)})
        p += 12
    G = []
    for g in range(ng):
        a, b, c, d = struct.unpack_from('<HHHh', data, p)
        G.append({'first': a, 'last': b, 'ref_vertex': c, 'cutoff': d})
        p += 8
    m.update({'kind': 'polygon', 'size': len(data), 'vertices': V, 'faces': F, 'groups': G, '_consumed': p,
              'lod': {'radius': h[5], 'switch_depth': h[6], 'draw_limit': h[7], 'low_detail_group': h[8],
                      'group_cutoffs': [g['cutoff'] for g in G if g['cutoff'] != -1]}})
    return m


def encode_model(m):
    h = m['header']
    b = bytearray(struct.pack('<10h', *h))
    if m['kind'] == 'sprite':
        s = m['sprite']
        d = [x['dist'] for x in s['slots']]; f = [x['frame'] for x in s['slots']]
        b += struct.pack('<19h', *(d[0:4] + f[0:4] + [s['radius'], s['draw_limit']] + d[4:8] + f[4:8] + [s['w26']]))
        b += bytes.fromhex(s['sheet_raw_hex'])
        return bytes(b[:6]) + bytes(b[20:])                         # the sprite fields start at +6
    for v in m['vertices']:
        b += struct.pack('<3h', *v)
    for f in m['faces']:
        b += struct.pack('<H', f['n']) + bytes(f['idx4']) + bytes(f['scratch']) + bytes([f['flag'], f['colour']])
    for g in m['groups']:
        b += struct.pack('<HHHh', g['first'], g['last'], g['ref_vertex'], g['cutoff'])
    return bytes(b)


def model_sources():
    """[(export name, source path, origin)] for every AGE model file: DATA.STL order, then the intro-only
    models, then the .3DB stand-ins."""
    srcs = []
    order = [l.split()[0] for l in open(ext('models', 'DATA', '_index.txt')) if l.strip()]
    for n in order:
        srcs.append((n.upper(), ext('models', 'DATA', n), 'DATA.STL'))
    stl = {n.upper() for n in order}
    for p in sorted(glob.glob(ext('INTRO', '*.3D'))):
        n = os.path.basename(p).upper()
        srcs.append((n, p, 'INTRO.STK' + (' (= DATA.STL copy)' if n in stl else '')))
    for p in sorted(glob.glob(ext('WORLD', '*.3DB'))):
        srcs.append((os.path.basename(p).upper(), p, 'WORLD.STK'))
    return srcs, order


def step_models():
    srcs, order = model_sources()
    models = {}
    files = 0
    for name, path, origin in srcs:
        data = open(path, 'rb').read()
        m = parse_model(data)
        assert m['_consumed'] == len(data), (name, m['_consumed'], len(data))
        assert encode_model(m) == data, name
        files += 1
        key = name
        if key in models:                                          # INTRO copies of STL models
            assert sha1(data) == models[key]['sha1'], name
            models[key]['also_in'].append(origin)
            continue
        m.update({'name': name, 'source': origin, 'sha1': sha1(data), 'also_in': []})
        models[key] = m
        shutil.copyfile(path, out('models', name))
    with open(out('models', '_data_stl_order.txt'), 'w') as f:
        f.write('\n'.join(n.upper() for n in order) + '\n')
    poly = [m for m in models.values() if m['kind'] == 'polygon']
    spr = [m for m in models.values() if m['kind'] == 'sprite']
    doc = {'game': GAME, 'format': 'age-models-1',
           'notes': ['raw files are next to this JSON (NAME.3D, NAME.3DB); the GE loader layout applies with '
                     'version 5, see docs/export_formats.md',
                     'vertices are in the original Y-down frame (GE remake maps (x,y,z) -> (x,-y,-z)/16)',
                     'face colour < 16 = flat palette index of the level CLT; >= 16 = gradient ramp (colour & 0xF0)+0..15',
                     'sprite models have no geometry: slots = (max view depth, frame index into the sheet RXY); see '
                     'sprites/sprites.json'],
           'header_fields': HDR_NAMES,
           'counts': {'files_parsed': files, 'unique_models': len(models), 'polygon': len(poly), 'sprite': len(spr),
                      'polygon_files_including_intro_duplicates': files - len(spr),
                      'gradient_faces': sum(1 for m in poly for f in m['faces'] if f['gradient'])},
           'models': models}
    wjson(out('models', 'models.json'), doc)
    print('models: %d files parsed, %d unique (%d polygon, %d sprite)' % (files, len(models), len(poly), len(spr)))


# ------------------------------------------------------------------------------------------------ sprites
# Base sprite sheets and the planet palette they are drawn with (sheet chosen by the sprite models of each
# world; PICTURE loads in the level scripts, op 0x3B -> 1631:275E blits into world+0x5E = the sheet surface).
SHEET_PLANET = {'1MOND': 2, '1MOND1': 1, '1MOND2': 4}
# rows of the two creature bands: the level scripts load a 1H*/1B* sheet (66 rows, drawn from source row 0)
# at y=69 / y=135 (1MOND, 1MOND1) or y=68 / y=134 (1MOND2).
SHEET_BANDS = {'1MOND': (69, 135), '1MOND1': (69, 135), '1MOND2': (68, 134)}
BAND_H = 66
# sprite model -> creature/NPC band sheet that is loaded for it (names truncated to 8 chars by DOS)
SPRITE_BAND_SHEET = {
    'ALIEN': '1BALIEN', 'BONZE': '1BBONZE', 'BONZE2': '1BBONZE', 'BOSSU': '1BBOSSU', 'BOSSU2': '1BBOSSU',
    'BOUYON': '1HBOUYON', 'BOUYON2': '1HBOUYON', 'CHEFSOLD': '1BCHEFSO', 'CLOPORT': '1HCLOPOR',
    'CRABE': '1HCRABE', 'CRABE2': '1HCRABE', 'CRAPAUD': '1BCRAPO', 'DOUANIER': '1HDOUANE', 'DOUANE2': '1HDOUANE',
    'ESCARGO': '1BESCAR', 'FISH': '1HFISH', 'FISH2': '1HFISH', 'FOURBE': '1HFOURBE', 'FOURBE2': '1HFOURBE',
    'GORE': '1HGORE', 'GREMLIN': '1BGREMLI', 'MARCHAND': '1BMARCH', 'MEDUSE': '1BMEDUSE', 'MEDUSE2': '1BMEDUSE',
    'MOTO': '1BMOTO', 'MOTO2': '1BMOTO', 'MUTANTE': '1HMUTANT', 'PIEUVRE': '1BPIEU', 'PIEUVRE2': '1BPIEU',
    'PRETRE': '1HPRETRE', 'PRETRE2': '1HPRETRE', 'ROBERT': '1BROBERT', 'ROBOTBM': '1HROBOBM',
    'ROBOTBM2': '1HROBOBM', 'ROBY': '1BROBY', 'TECHNO': '1BTECHNO', 'TECHNO2': '1BTECHNO', 'TECHNO3': '1BTECHNO',
    'TEKNOTE': '1BTEKNOT', 'TORTUE': '1BTORTUE', 'VERS': '1HVERS', 'YODA': '1HYODA',
}


def read_rxy(path):
    """-> (rects of the whole file, count field). Several RXY files hold more 8-byte rects than their count
    word says (1MOND: 54 of 69, 1MOND1: 60 of 86); sprite models use frames beyond the count (CACTUS 81,
    POTO3 85), so the engine reads the rects by file size."""
    d = open(path, 'rb').read()
    n = struct.unpack_from('<H', d)[0]
    k = (len(d) - 2) // 8
    return [list(struct.unpack_from('<4h', d, 2 + 8 * i)) for i in range(k)], n


def decode_cmp_file(path):
    from cmp2png import decode_cmp
    return bytearray(decode_cmp(open(path, 'rb').read()))


def png_indexed(pix, w, h, pal, path, transparent0=False):
    from PIL import Image
    im = Image.new('P', (w, h))
    im.putdata(bytes(pix[:w * h]))
    im.putpalette([c for rgb in pal for c in rgb])
    if transparent0:
        im.info['transparency'] = 0
        im.save(path, transparency=0)
    else:
        im.save(path)
    return im


def crop(pix, rect):
    l, r, t, b = rect
    w, h = r - l + 1, b - t + 1
    o = bytearray(w * h)
    for y in range(h):
        sy = t + y
        if 0 <= sy < 200:
            for x in range(w):
                sx = l + x
                if 0 <= sx < 320:
                    o[y * w + x] = pix[sy * 320 + sx]
    return o, w, h


def band_of(sheet, rect):
    yH, yB = SHEET_BANDS[sheet]
    t = rect[2]
    if t >= yB - 1:
        return 'B'
    if t >= yH - 1:
        return 'H'
    return 'base'


def step_sprites():
    from PIL import Image
    mj = rjson(out('models', 'models.json'))
    sheets = {}
    for s in SHEET_PLANET:
        rects, cnt = read_rxy(ext('WORLD', s + '.RXY'))
        sheets[s] = {'pix': decode_cmp_file(ext('WORLD', s + '.CMP')), 'rects': rects, 'rxy_count_field': cnt,
                     'palette': 'JOUR_%d.CLT' % SHEET_PLANET[s]}
    bands = {}
    for p in sorted(glob.glob(ext('WORLD', '1[HB]*.CMP')) + glob.glob(ext('WORLD', '1MOND2[BC].CMP'))):
        bands[os.path.basename(p)[:-4]] = decode_cmp_file(p)
    # sheet PNGs (day palette) + rect tables
    for s, S in sheets.items():
        pal = clt8(ext('WORLD', S['palette']))
        png_indexed(S['pix'], 320, 200, pal, out('sprites', 'sheets', s + '.png'), True)
    for b, pix in bands.items():
        planet = 4 if b.startswith('1MOND2') else 1
        png_indexed(pix, 320, 200, clt8(ext('WORLD', 'JOUR_%d.CLT' % planet)), out('sprites', 'sheets', b + '.png'), True)
    res = {}
    for name, m in mj['models'].items():
        if m['kind'] != 'sprite':
            continue
        s = m['sprite']; sheet = s['sheet']; S = sheets[sheet]
        base = name.rsplit('.', 1)[0]
        band_sheet = SPRITE_BAND_SHEET.get(base)
        comp = bytearray(S['pix'])
        frames_band = set()
        for sl in s['slots']:
            if sl['frame'] >= 0:
                frames_band.add(band_of(sheet, S['rects'][sl['frame']]))
        used_band = None
        if band_sheet:
            cand = [b for b in ('H', 'B') if b in frames_band]
            assert len(cand) == 1, (name, frames_band)
            used_band = cand[0]
            y0 = SHEET_BANDS[sheet][0 if used_band == 'H' else 1]
            src = bands[band_sheet]
            for y in range(BAND_H):
                if y0 + y < 200:
                    comp[(y0 + y) * 320:(y0 + y + 1) * 320] = src[y * 320:(y + 1) * 320]
        pal = clt8(ext('WORLD', S['palette']))
        frames = []
        for k, sl in enumerate(s['slots']):
            if sl['frame'] < 0:
                frames.append(None)
                continue
            rect = S['rects'][sl['frame']]
            pix, w, h = crop(comp, rect)
            fn = '%s/%d_f%02d.png' % (base, k, sl['frame'])
            png_indexed(pix, w, h, pal, out('sprites', base, '%d_f%02d.png' % (k, sl['frame'])), True)
            frames.append({'slot': k, 'max_depth': sl['dist'], 'frame': sl['frame'], 'rect_lrtb': rect,
                           'size': [w, h], 'band': band_of(sheet, rect), 'png': fn})
        res[name] = {'sheet': sheet, 'palette': S['palette'], 'radius': s['radius'], 'draw_limit': s['draw_limit'],
                     'w26': s['w26'], 'band_sheet': band_sheet, 'band': used_band, 'frames': frames,
                     'anchor': 'bottom-centre of the frame at the object position (2B22:06E1..080C)'}
    doc = {'game': GAME, 'format': 'age-sprites-1',
           'rule': 'draw the first slot k (0..7) with frame >= 0 and max_depth > view depth (2B22:06E1); no scaling at '
                   'run time; colour 0 transparent; frame rects are <sheet>.RXY entries {left,right,top,bottom}',
           'bands': {'note': 'creature/NPC images are not in the base sheet: the level scripts copy a 66-row 1H*/1B* '
                             'sheet into one of two bands of the sheet surface with PICTURE (op 0x3B, 1631:275E -> '
                             'world+0x5E). The frames of a model in a band show whatever sheet the script loaded '
                             'last; band_sheet is the one named like the model (the PNGs are composed with it).',
                     'rows': {k: {'H': v[0], 'B': v[1], 'height': BAND_H} for k, v in SHEET_BANDS.items()}},
           'sheets': {k: {'palette': v['palette'], 'rects_lrtb': v['rects'], 'rxy_count_field': v['rxy_count_field'],
                          'png': 'sheets/%s.png' % k} for k, v in sheets.items()},
           'band_sheets': sorted(bands),
           'sprites': res}
    wjson(out('sprites', 'sprites.json'), doc)
    print('sprites: %d sprite models, %d frame PNGs, %d sheets + %d band sheets' % (
        len(res), sum(1 for r in res.values() for f in r['frames'] if f), len(sheets), len(bands)))


# ------------------------------------------------------------------------------------------------ palettes
def night_weight(t):
    """1DEE:0BDD..0C5D: night weight w (0 = day, 32 = night) for the clock t = [0x96F] (0..359)."""
    if t >= 0x158 or t <= 0x10:                                     # 344..359, 0..16: dawn, w 32 -> 0
        if t >= 0x158:
            t -= 360
        return 32 - (t + 16)
    if 0xA4 <= t <= 0xC4:                                           # 164..196: dusk, w 0 -> 32
        return t - 0xA4
    return 0 if 0x10 < t < 0xA4 else 32


def ramp70(w):
    """1DEE:0D04..0D8A: the 16 DAC entries 0x70..0x7F (6-bit) for night weight w."""
    o = []
    for i in range(16):
        a = (15 - i) * 42 // 10
        c = (15 - i) * 8 // 3
        o.append([((a * (32 - w)) >> 5) + ((c * w) >> 5), (c * (32 - w)) >> 5, (a * w) >> 5])
    return o


def blend_e0(jour6, nuit6, w):
    """1DEE:0D8C..0E4D: DAC 0xE0..0xFF = (NUIT*w >> 5) + (JOUR*(32-w) >> 5), per component (6-bit)."""
    return [[((nuit6[0xE0 + i][k] * w) >> 5) + ((jour6[0xE0 + i][k] * (32 - w)) >> 5) for k in range(3)]
            for i in range(32)]


def step_palettes():
    pals = {}
    for p in sorted(glob.glob(ext('*', '*.CLT'))):
        n = os.path.basename(p).upper()
        arch = os.path.basename(os.path.dirname(p))
        raw = open(p, 'rb').read()
        key = n if n not in pals else '%s/%s' % (arch, n)
        if n in pals and bytes.fromhex(pals[n]['raw_hex']) == raw:
            pals[n]['also_in'].append(arch)
            continue
        pals[key] = {'archive': arch, 'also_in': [], 'rgb8': [list(c) for c in clt8(p)], 'raw_hex': raw.hex(),
                     'flag_bits_6_7_entries': sum(1 for b in raw if b & 0xC0)}
    wjson(out('palettes', 'palettes.json'), {'game': GAME, 'format': 'age-palettes-1',
                                            'note': 'CLT = 256 x RGB 6-bit (768 bytes); rgb8 = round(c*255/63); bits 6-7 '
                                                    'are masked by the players (IMD 0578:00AC)', 'palettes': pals})
    # day/night tables
    dn = {'game': GAME, 'format': 'age-daynight-1',
          'clock': {'variable': '[0x96F]', 'range': [0, 359], 'start_new_game': 90,
                    'step': '+1 every 32 x 45 ms ~= 1.44 s of play (1DEE:0F78..0FC1); EXTERN 8 sets it',
                    'day_length_s': round(360 * 1.44, 1)},
          'night_weight': {'meaning': 'w = 0 full day (JOUR), 32 full night (NUIT) -- 1DEE:0BDD',
                           'phases': {'day': [17, 163], 'dusk': [164, 196], 'night': [197, 343], 'dawn': [344, 16]},
                           'by_clock': [night_weight(t) for t in range(360)]},
          'applies_when': '[0x25D8] = 1 (3D level); palettes NUIT_<p>/JOUR_<p> of the level planet digit p; the '
                          'routine runs only when the clock changed and not while dead ([0x806])',
          'dac_writes': [
              {'entries': '0xE0..0xFF', 'formula': '(NUIT*w >> 5) + (JOUR*(32-w) >> 5) per 6-bit component'},
              {'entries': '0xE0..0xEF', 'override': 'flat colour ([0x85A],[0x27F4],[0x27F5]) while [0x85A] != 0xFF (PALETTE op idx 21)'},
              {'entries': '0xF0..0xFF', 'override': 'flat colour ([0x85B],[0x2822],[0x2823]) while [0x85B] != 0xFF (PALETTE op idx 22)'},
              {'entries': '0x70..0x7F', 'formula': 'i=0..15: a=(15-i)*42//10, c=(15-i)*8//3; R=(a*(32-w)>>5)+(c*w>>5), '
                                                   'G=c*(32-w)>>5, B=a*w>>5 (warm by day, violet by night)'},
              {'entries': '0x04..0x0E', 'formula': 'saved PALETTE colours [0x24BA+3i] * (64-w) >> 6 (night = half bright)'}],
          'ramp_70_by_weight': [ramp70(w) for w in range(33)],
          'blend_e0_by_planet_and_weight': {}}
    for p in (1, 2, 3, 4):
        j, nn = ext('WORLD', 'JOUR_%d.CLT' % p), ext('WORLD', 'NUIT_%d.CLT' % p)
        if os.path.exists(j) and os.path.exists(nn):
            J, N = clt6(j), clt6(nn)
            diff = [i for i in range(256) if J[i] != N[i]]
            dn['blend_e0_by_planet_and_weight'][str(p)] = {
                'jour_nuit_differ_in': [min(diff), max(diff)] if diff else None,
                'tables_6bit': [blend_e0(J, N, w) for w in range(33)]}
    wjson(out('palettes', 'daynight.json'), dn, indent=None)
    # preview strip: per planet, the 32 sky entries over a day
    from PIL import Image
    for p, t in dn['blend_e0_by_planet_and_weight'].items():
        im = Image.new('RGB', (360, 64))
        px = im.load()
        for c in range(360):
            tab = t['tables_6bit'][night_weight(c)]
            for k in range(32):
                rgb = tuple(to8(v) for v in tab[k])
                px[c, 2 * k] = rgb; px[c, 2 * k + 1] = rgb
        im.resize((720, 128), Image.NEAREST).save(out('palettes', 'daynight_planet%s.png' % p))
    print('palettes: %d CLT, day/night tables for planets %s' % (len(pals), sorted(dn['blend_e0_by_planet_and_weight'])))


# ------------------------------------------------------------------------------------------------ worlds
def parse_world_exact(data):
    """world3dw_age.parse_3dw + the raw bytes the encoder needs (padding after names, editor path)."""
    import world3dw_age as W
    w = W.parse_3dw(data)
    # recover raw name slots and editor path
    r = 2
    if data[r]:
        r += 1
        si = 0
        while True:
            n = struct.unpack_from('<H', data, r + 2)[0]
            for j in range(n):                                     # keep the pad byte of each instruction
                w['scripts'][si]['code'][j]['pad'] = data[r + 4 + 16 * j + 1]
            r += 4 + 16 * n
            si += 1
            more = data[r]; r += 1
            if more != 0xFF:
                break
    else:
        r += 1
    r += 20 + 4
    names_raw = []
    while data[r] != 0:
        names_raw.append(data[r:r + 13].hex()); r += 13
    terminator = data[r:r + 2].hex()
    w['_raw'] = {'model_name_slots_hex': names_raw, 'name_terminator_hex': terminator,
                 'script_list_flag': data[2]}
    return w


def encode_world(w):
    b = bytearray(struct.pack('<H', w['version']))
    if w['scripts']:
        b.append(w['_raw']['script_list_flag'])
        for i, s in enumerate(w['scripts']):
            b += struct.pack('<hH', s['id'], len(s['code']))
            for c in s['code']:
                b += struct.pack('<BBiiih', c['op'], c.get('pad', 0), c['a'], c['b'], c['c'], c['d'])
            b.append(0xFF if i + 1 < len(w['scripts']) else w['_raw'].get('script_end_byte', 0))
    else:
        b.append(w['_raw']['script_list_flag'])
    h = w['header']
    b += struct.pack('<10h', h['view_range'], h['w2A'], h['w2C'], h['w2E'], h['w30'], h['w32'], h['w34'],
                     h['colour_38'], h['colour_36'], h['w3A'])
    b += struct.pack('<Hh', len(w['objects']), h['w3C'])
    for nh in w['_raw']['model_name_slots_hex']:
        b += bytes.fromhex(nh)
    b += bytes.fromhex(w['_raw']['name_terminator_hex'])
    for o in w['objects']:
        b += struct.pack('<HBBBh3i', o['model_index'], o['editor_byte'], o['flags'], o['type'], o['id'], *o['pos'])
        if o['type'] == 0:
            for row in o['matrix']:
                b += struct.pack('<3h', *row)
            b += struct.pack('<3h', *o['angles'])
        elif o['type'] in (2, 3):
            b += struct.pack('<h', o['yaw'])
    b += struct.pack('<H', len(w['boxes'])) + bytes(x['prefix_byte'] for x in w['boxes'])
    for x in w['boxes']:
        b += struct.pack('<6iBBhhhh', *x['min'], *x['max'], x['b18'], x['b19'], x['w1A'], x['w1C'],
                         x['attach_object'], x['id'])
    b += bytes.fromhex(w['editor_path_raw_hex'])
    b += struct.pack('<H', len(w['zones'])) + bytes(z['prefix_byte'] for z in w['zones'])
    for z in w['zones']:
        b += struct.pack('<4ihH', z['x1'], z['z1'], z['x2'], z['z2'], z['id'], z['extra_word'])
    b += struct.pack('<H', len(w['section7'])) + bytes(x['prefix_byte'] for x in w['section7'])
    for x in w['section7']:
        b += struct.pack('<6ihH', *x['v'], x['id'], x['extra_word'])
    b += struct.pack('<H', len(w['polylines']))
    for pg in w['polylines']:
        b += bytes([len(pg['points']), pg['tag']])
    for pg in w['polylines']:
        for pt in pg['points']:
            b += struct.pack('<2i', *pt)
    b += struct.pack('<H', len(w['segments'])) + bytes(s['tag'] for s in w['segments'])
    for s in w['segments']:
        b += struct.pack('<4i', s['x1'], s['z1'], s['x2'], s['z2'])
    b += struct.pack('<H', len(w['sequences']))
    for q in w['sequences']:
        b += struct.pack('<3h', q['id'], q['first_key'], q['count'])
    b += struct.pack('<H', len(w['keyframes']))
    for k in w['keyframes']:
        b += struct.pack('<3i9hh', *k['pos'], *[v for row in k['matrix'] for v in row], k['w1E'])
    b += bytes(w['trailing_bytes'])
    return bytes(b)


# behaviour-script opcode names (2ED1:0DD5, switch table cs:2090 / handlers cs:20DC; checked in EMPIRE.bin)
BEHAVIOUR_OPS = {
    0x01: 'set_velocity(a,b,c)', 0x03: 'translate(a,b,c)', 0x04: 'wait(d)', 0x05: 'rotate_rel(a,b,c)',
    0x06: 'rotate_abs(a,b,c)', 0x07: 'goto(label d)', 0x08: 'label(d)', 0x09: 'stop_self',
    0x0a: 'start_actors(id d)', 0x0b: 'stop_actors(id d)', 0x0c: 'set_pos(a,b,c)',
    0x0d: 'hide_self', 0x0e: 'show_self',            # &= 0x7FFF / |= 0x8000 (2ED1:1324 / 1330), same as GE 2A8E:07D1/07DD
    0x0f: 'set_forward_speed(a)', 0x10: 'set_velocity_timed(a,b,c,d)', 0x11: 'set_angular_velocity(a,b,c)',
    0x12: 'nop', 0x13: 'loop_begin(count d)', 0x14: 'loop_end', 0x15: 'move_forward(a)',
    0x16: 'reset_to_initial_pose', 0x17: 'event(d)', 0x18: 'if_condition(d)', 0x19: 'morph_step(d)',
    0x1a: 'if_morph_direction_changed', 0x1b: 'morph_auto(d)', 0x1c: 'morph_setup(a->b)', 0x1d: 'morph_frame(d)',
    0x1e: 'show_id(d)', 0x1f: 'hide_id(d)',          # 2ED1:18A4 |= 0x8000 / 18E4 &= 0x7FFF
    0x24: 'block_until_done(d)', 0x25: 'set_actor_5E(d)', 0x26: 'clear_actor_5E', 0x28: 'bad_seq(fatal)',
    0x2b: 'play_sequence(a,b,c,d)', 0x2c: 'set_actor_64(id d = a)', 0x2d: 'call_2ED1_000B(a,b,c,d)',
    0xff: 'end(restart)',
}


def world_export(name, w, items_by_obj_id=None, obj_catalogue=None):
    """Convert the AGE parse to the GE world JSON schema (reveng ge/tools/world3dw.py) + AGE sections."""
    hdr = w['header']
    out_w = {'version': w['version'], 'game': GAME, 'format': 'age-3dw-15',
             'scripts': [], 'header': {'view_range': hdr['view_range_28'], 'w2A': hdr['w2A'], 'w2C': hdr['w2C'],
                                       'w2E': hdr['w2E'], 'w30': hdr['w30'], 'w32': hdr['w32'], 'w34': hdr['w34'],
                                       'colour_38': hdr['w38'], 'colour_36': hdr['w36'], 'w3A': hdr['pitch_3A'],
                                       'w3C': hdr['focal_3C']},
             'header_meaning': {'view_range': 'world+0x28; AGE 400..20000 (GE 190..300); /3 at load in 3D levels with '
                                              'low detail (116C:1F9C)',
                                'w3A': 'view pitch (world+0x3A): Up/Down keys +-16, clamped -100..400, recentres '
                                       'by 5/tick to [0x25F6] (07B9:08C3, 0B3D, 0D52)',
                                'w3C': 'focal length (2C81:0247 arg)',
                                'colour_36/colour_38': 'GE EGA fade colours; AGE values 0..11, reader not traced'},
             'models': w['models'], 'objects': [], 'boxes': w['boxes'],
             'editor_path': w['editor_path'], 'editor_path_raw_hex': None,
             'zones': w['zones'], 'section7': w['section7'],
             'polylines': w['ground_polygons'], 'segments': w['segments'], 'sequences': w['sequences'],
             'keyframes': w['keyframes'], 'trailing_bytes': w['trailing_bytes'],
             '_raw': w['_raw'], '_consumed': w['_consumed'], '_size': w['_size']}
    for s in w['scripts']:
        code = []
        for c in s['code']:
            c = dict(c); c['name'] = BEHAVIOUR_OPS.get(c['op'], 'op_%02x' % c['op']); code.append(c)
        out_w['scripts'].append({'id': s['id'], 'bind': s['bind'], 'code': code})
    for o in w['objects']:
        o = dict(o)
        if obj_catalogue is not None and o['model'] == 'NULOS.3D' and o['id'] in obj_catalogue:
            o['item_model'] = obj_catalogue[o['id']]                  # placeholder of a global item (OBJ.3DW)
        out_w['objects'].append(o)
    return out_w


def step_worlds():
    import world3dw_age as W
    mj = rjson(out('models', 'models.json'))['models']
    files = sorted(glob.glob(ext('WORLD', '*.3DW')) + glob.glob(ext('INTRO', '*.3DW')))
    # OBJ.3DW: id -> model (the global item models, loaded as 30 extra slots, 116C:14AF)
    objw = parse_world_exact(open(ext('WORLD', 'OBJ.3DW'), 'rb').read())
    catalogue = {}
    for o in objw['objects']:
        catalogue.setdefault(o['id'], o['model'])
    summary = []
    for fn in files:
        data = open(fn, 'rb').read()
        w = parse_world_exact(data)
        name = os.path.basename(fn).upper().split('.')[0]
        # editor path raw bytes: locate after the boxes
        x = world_export(name, w, obj_catalogue=catalogue if name != 'OBJ' else None)
        x['_name'] = name
        x['_source'] = os.path.relpath(fn, EXT).replace(os.sep, '/')
        # find editor path raw: re-encode with a placeholder to locate offset
        x['editor_path_raw_hex'] = _editor_raw(data, w)
        x['_raw']['script_end_byte'] = _script_end_byte(data)
        enc = encode_world(x)
        assert enc == data, (name, len(enc), len(data), _first_diff(enc, data))
        missing = sorted({o['model'] for o in x['objects'] if o['model'].upper() not in mj})
        x['_missing_models'] = missing
        x['_sprite_models'] = sorted({o['model'] for o in x['objects'] if mj.get(o['model'].upper(), {}).get('kind') == 'sprite'})
        x['sprite_sheets'] = sorted({mj[m.upper()]['sprite']['sheet'] for m in x['_sprite_models']})
        planet = int(name[1]) if name[0] == 'M' else None
        x['palette'] = {'day': 'JOUR_%d.CLT' % planet, 'night': 'NUIT_%d.CLT' % planet} \
            if planet and os.path.exists(ext('WORLD', 'JOUR_%d.CLT' % planet)) else None
        ps = [o for o in x['objects'] if o['id'] == 1]
        if name != 'OBJ' and ps:
            o = ps[0]
            x['player_start'] = {'obj_index': o['index'], 'model': o['model'], 'pos': o['pos'],
                                 'matrix': o.get('matrix'), 'angles': o.get('angles'),
                                 'eye_height_units': -o['pos'][1],
                                 'source': 'first .3DW object with id 1 ("Moi introuvable." if none): hidden '
                                           '(flags &= 0x7FFF), camera placed at its position (116C:1E2C..1F5C, '
                                           '07B9:0DD6); GE used id 99'}
        wjson(out('worlds', name + '.json'), x)
        summary.append('%s: %d objects, %d scripts, %d zones, %d polys, %d segments, %d seq/%d keys, start %s' % (
            name, len(x['objects']), len(x['scripts']), len(x['zones']), len(x['polylines']), len(x['segments']),
            len(x['sequences']), len(x['keyframes']), x.get('player_start', {}).get('pos')))
    wjson(out('worlds', 'obj_catalogue.json'), {'note': 'OBJ.3DW object id -> model: the models of the global '
                                                         'items (ALL.DAT item.model = OBJ.3DW object index)',
                                                 'by_id': {str(k): v for k, v in sorted(catalogue.items())},
                                                 'by_index': [o['model'] for o in objw['objects']]})
    print('worlds: %d files\n  ' % len(files) + '\n  '.join(summary))


def _first_diff(a, b):
    for i in range(min(len(a), len(b))):
        if a[i] != b[i]:
            return i
    return min(len(a), len(b))


def _script_end_byte(data):
    r = 2
    if not data[2]:
        return 0
    r += 1
    while True:
        n = struct.unpack_from('<H', data, r + 2)[0]
        r += 4 + 16 * n
        more = data[r]; r += 1
        if more != 0xFF:
            return more


def _editor_raw(data, w):
    """The 64-byte editor path slot follows the box records (34 bytes each)."""
    # walk to the box section: everything before it is re-encodable from w; compute its offset
    r = 2
    if data[2]:
        r += 1
        while True:
            n = struct.unpack_from('<H', data, r + 2)[0]
            r += 4 + 16 * n
            more = data[r]; r += 1
            if more != 0xFF:
                break
    else:
        r += 1
    r += 20 + 4 + 13 * len(w['models']) + 2
    for o in w['objects']:
        r += 19 + (24 if o['type'] == 0 else 2 if o['type'] in (2, 3) else 0)
    nb = struct.unpack_from('<H', data, r)[0]
    r += 2 + nb + 34 * nb
    return data[r:r + 64].hex()


# ------------------------------------------------------------------------------------------------ main
STEPS = ['models', 'sprites', 'palettes', 'worlds', 'levels', 'dialogue', 'rooms', 'images', 'docs', 'sounds',
         'music', 'video', 'text', 'previews']


def main(argv):
    steps = argv or STEPS
    mod = {'levels': 'export_age_levels', 'dialogue': 'export_age_levels', 'rooms': 'export_age_media',
           'images': 'export_age_media', 'docs': 'export_age_media', 'sounds': 'export_age_media',
           'music': 'export_age_media', 'video': 'export_age_media', 'text': 'export_age_media',
           'previews': 'export_age_previews', 'install': 'install_age_data'}
    for s in steps:
        t = time.time()
        if s in mod:
            getattr(__import__(mod[s]), 'step_' + s)()
        else:
            globals()['step_' + s]()
        print('  [%s %.1fs]' % (s, time.time() - t))


if __name__ == '__main__':
    main(sys.argv[1:])
