"""Builds the classic-cockpit assets in this folder from the decoded original files in ../../reveng ge/.

  python make_assets.py

- frame_p{1,2,4}.png  EMPFD.CMP in each planet palette, RGBA. The windscreen (colour 0 connected to the
                      HELP.RXY 3D-window rect) is made transparent so the live 3D view shows through.
- icons_p{1,2,4}.png  EMPFACC.CMP (HUD widget states), colour 0 transparent (blit mode 3).
- font8.png           EMPIRE8.LET (6x6, codes 0x20..0xE1) as a 16-column atlas of 8x8 cells (glyph at +1,+1,
                      so filtered sampling never bleeds between glyphs), white on clear.
- palettes.json       the 16 EMPFD colours of each planet palette ("1", "2", "4").
- HELP.RXY            copied as is; scripts/cockpit/classic_layout.gd parses it at runtime.
"""
import os, json, shutil
from collections import deque
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
RE = os.path.normpath(os.path.join(HERE, '..', '..', 'reveng ge'))
IMG = os.path.join(RE, 'assets', 'images')


def rxy(path):
    d = open(path, 'rb').read()
    n = int.from_bytes(d[:2], 'little')
    out = []
    for i in range(n):
        v = [int.from_bytes(d[2 + 8 * i + 2 * k:4 + 8 * i + 2 * k], 'little', signed=True) for k in range(4)]
        out.append(tuple(v))  # left, right, top, bottom (inclusive)
    return out


def windscreen_mask(im, rect):
    """Colour-0 pixels of the 3D-window rect, 4-connected (the knob domes below it also use colour 0)."""
    l, r, t, b = rect
    w, h = im.size
    px = im.load()
    seen = set()
    q = deque()
    for y in range(t, b + 1):
        for x in range(l, r + 1):
            if px[x, y] == 0:
                q.append((x, y)); seen.add((x, y))
    while q:
        x, y = q.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if l <= nx <= r and t <= ny <= b and (nx, ny) not in seen and px[nx, ny] == 0:
                seen.add((nx, ny)); q.append((nx, ny))
    return seen


def to_rgba(im, clear):
    pal = im.getpalette()
    out = Image.new('RGBA', im.size)
    src = im.load(); dst = out.load()
    for y in range(im.size[1]):
        for x in range(im.size[0]):
            c = src[x, y]
            dst[x, y] = (0, 0, 0, 0) if clear(x, y, c) else (pal[c * 3], pal[c * 3 + 1], pal[c * 3 + 2], 255)
    return out


def main():
    help_rxy = os.path.join(RE, 'extracted', 'EMPIRE', 'HELP.RXY')
    shutil.copy(help_rxy, os.path.join(HERE, 'HELP.RXY'))
    rects = rxy(help_rxy)
    pals = {}
    for p, suffix in ((1, ''), (2, '_p2'), (4, '_p4')):
        im = Image.open(os.path.join(IMG, 'EMPFD%s.png' % suffix))
        pal = im.getpalette()[:48]
        pals[str(p)] = ['#%02x%02x%02x' % tuple(pal[i * 3:i * 3 + 3]) for i in range(16)]
        glass = windscreen_mask(im, rects[21])
        to_rgba(im, lambda x, y, c: (x, y) in glass).save(os.path.join(HERE, 'frame_p%d.png' % p))
        ic = Image.open(os.path.join(IMG, 'EMPFACC%s.png' % suffix))
        to_rgba(ic, lambda x, y, c: c == 0).save(os.path.join(HERE, 'icons_p%d.png' % p))
    d = open(os.path.join(RE, 'extracted', 'EMPIRE', 'EMPIRE8.LET'), 'rb').read()
    w, h, first, last = d[:4]
    n = last - first + 1
    atlas = Image.new('RGBA', (16 * 8, ((n + 15) // 16) * 8), (0, 0, 0, 0))
    px = atlas.load()
    for g in range(n):
        gx, gy = (g % 16) * 8 + 1, (g // 16) * 8 + 1
        for y in range(h):
            bits = d[4 + g * h + y]
            for x in range(w):
                if bits & (0x80 >> x):
                    px[gx + x, gy + y] = (255, 255, 255, 255)
    atlas.save(os.path.join(HERE, 'font8.png'))
    with open(os.path.join(HERE, 'palettes.json'), 'w') as f:
        json.dump(pals, f, indent=1)
    print('glass pixels', len(glass), 'font', w, h, hex(first), hex(last))


if __name__ == '__main__':
    main()
