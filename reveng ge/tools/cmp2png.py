"""Galactic Empire (Coktel Vision 1990) .CMP -> PNG converter, plus .RXY sprite splitter.

CMP format (see docs/format_2d.md; decoder = GO.EXE 115F:0009 (EGA path), dispatched from 10B4:07EF):
  headerless stream of RLE runs over a 320x200 4-bit image, row-major.
    b = byte;  colour = b >> 4
    if b & 8:  count = b & 7                     (1-byte run, 1..8 pixels)
    else:      count = ((b & 7) << 8) | next byte (2-byte run, 1..2048 pixels)
    emit colour (count + 1) times
  Colour 0 runs are skipped when drawing (the target rect is cleared to 0 first unless flag set).
  Decoding stops when the 320 x surfaceHeight area is full (every CMP in the game is exactly 64000 px).

RXY format (GO.EXE 0EE7:000E): u16 count; count x {s16 x1, s16 x2, s16 y1, s16 y2} (inclusive rect
  in the 320-wide sheet).

Palettes: 16-entry 6-bit VGA palettes live in the EXE data segments (addresses documented below).

Usage: python cmp2png.py            (converts everything into ../assets/images)
"""
import os, struct, glob, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXT = os.path.join(ROOT, 'extracted')
OUT = os.path.join(ROOT, 'assets', 'images')
EXE = os.path.join(ROOT, 'exe')

# (exe, DS paragraph base as file offset, DS offset of 48-byte VGA palette)
PALETTES = {
    'empire_p1': ('EMPIRE.bin', 0x3D540, 0x45E),  # planet 1 (12CE:2784 arg!=2,4)
    'empire_p2': ('EMPIRE.bin', 0x3D540, 0x42E),  # planet 2 (arg 2)
    'empire_p4': ('EMPIRE.bin', 0x3D540, 0x5BA),  # planet 4 / Tiph-Ether (arg 4)
    'j16':       ('EMPIRE.bin', 0x3D540, 0xB1C),  # J16.CMP  (1E5D:0BBE)
    'perfd16':   ('EMPIRE.bin', 0x3D540, 0xB90),  # PERFD16.CMP (1E5D:0B83)
    'dia2':      ('EMPIRE.bin', 0x3D540, 0x9B8),  # DIA2.CMP (1B7D:2654) == GO.EXE DS:00C0
    'go_pres1':  ('GO.bin', 0x1A160, 0x090),      # PRES1/PRES2 scene (03F1:1504)
    'go_pres3':  ('GO.bin', 0x1A160, 0x254),      # PRES3 scene (03F1:16C6)
    'go_dia2':   ('GO.bin', 0x1A160, 0x0C0),      # DIA2 scene (03F1:1BAF)
    'go_grille': ('GO.bin', 0x1A160, 0x8EE),      # copy-protection screen GRILLE6+GRILLE4 (0F69:01BF)
    'ega':       ('GO.bin', 0x1A160, 0x8A0),      # default EGA palette (0C75:0140)
    'dialogue':  ('EMPIRE.bin', 0x3D540, 0x8A8),  # conversation screen (17E4:292B..2951, all planets)
}

# which palette(s) each CMP is shown with
CMP_PAL = {
    'EMPFD': ['empire_p1', 'empire_p2', 'empire_p4'],
    'EMPSPK': ['dialogue'],
    'HEAD': ['dialogue'],
    'SAVE': ['empire_p1', 'empire_p2', 'empire_p4'],
    'EMPFACC': ['empire_p1', 'empire_p2', 'empire_p4'],
    'J16': ['j16'],
    'PERFD16': ['perfd16'],
    'DIA2': ['dia2'],
    'PRES1': ['go_pres1'], 'PRES1AC': ['go_pres1'], 'PRES2': ['go_pres1'],
    'PRES3': ['go_pres3'],
    'GRILLE4': ['go_grille'], 'GRILLE6': ['go_grille'],
}
DEFAULT_PAL = ['ega']   # PRESENT.EXE demo files: palette struct at DS:0600 = standard EGA


def load_palette(name):
    exe, base, off = PALETTES[name]
    d = open(os.path.join(EXE, exe), 'rb').read()[base + off: base + off + 48]
    pal = []
    for v in d:
        pal.append((v << 2) | (v >> 4))  # 6-bit -> 8-bit
    return pal


def decode_cmp(data, width=320, height=200):
    """Return list of colour indices (width*height)."""
    out = bytearray(width * height)
    pos = 0
    i = 0
    n = len(data)
    total = width * height
    while i < n and pos < total:
        b = data[i]; i += 1
        colour = b >> 4
        if b & 8:
            count = b & 7
        else:
            count = ((b & 7) << 8) | data[i]; i += 1
        end = min(pos + count + 1, total)
        if colour:
            out[pos:end] = bytes([colour]) * (end - pos)
        pos = end
    return out


def to_image(pixels, pal, width=320, height=200, transparent0=False):
    im = Image.frombytes('P', (width, height), bytes(pixels))
    im.putpalette(pal + [0] * (768 - len(pal)))
    if transparent0:
        im.info['transparency'] = 0
    return im


def read_rxy(path):
    d = open(path, 'rb').read()
    cnt = struct.unpack_from('<H', d)[0]
    n = (len(d) - 2) // 8
    return cnt, [struct.unpack_from('<4h', d, 2 + 8 * k) for k in range(n)]


def main():
    os.makedirs(os.path.join(OUT, 'sprites'), exist_ok=True)
    done = set()
    for f in sorted(glob.glob(os.path.join(EXT, '*', '*.CMP'))):
        name = os.path.splitext(os.path.basename(f))[0]
        data = open(f, 'rb').read()
        key = (name, data)
        if key in done:
            continue
        done.add(key)
        px = decode_cmp(data)
        pals = CMP_PAL.get(name, DEFAULT_PAL)
        for k, pn in enumerate(pals):
            pal = load_palette(pn)
            suffix = '' if k == 0 else '_' + pn.split('_')[-1]
            to_image(px, pal).save(os.path.join(OUT, name + suffix + '.png'))
        rxy = f[:-4] + '.RXY'
        if os.path.exists(rxy):
            cnt, recs = read_rxy(rxy)
            pal = load_palette(pals[0])
            sheet = to_image(px, pal, transparent0=True)
            for idx, (x1, x2, y1, y2) in enumerate(recs):
                if x2 < x1 or y2 < y1:
                    continue
                spr = sheet.crop((x1, y1, x2 + 1, y2 + 1))
                spr.info['transparency'] = 0
                spr.save(os.path.join(OUT, 'sprites', '%s_%02d.png' % (name, idx)), transparency=0)
            with open(os.path.join(OUT, 'sprites', name + '_rects.txt'), 'w') as t:
                t.write('# %s.RXY: count=%d  (x1,x2,y1,y2) inclusive\n' % (name, cnt))
                for idx, r in enumerate(recs):
                    t.write('%02d %s\n' % (idx, r))
        print(name, pals)


if __name__ == '__main__':
    main()
