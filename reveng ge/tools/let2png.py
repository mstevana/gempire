""".LET bitmap font -> PNG sheet (16 glyphs per row, 1px grid) + per-font metrics txt.

Format: u8 width, u8 height, u8 firstChar, u8 lastChar, then (last-first+1) glyphs of `height` bytes,
one byte per row, MSB = leftmost pixel (only the top `width` bits are used).
Characters >= 0x80 use the CP437-ish accented set of the game (French/German letters).
"""
import os, glob, hashlib
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'images', 'fonts')


def render(data, scale=1):
    w, h, first, last = data[:4]
    n = last - first + 1
    cols = 16
    rows = (n + cols - 1) // cols
    cw, ch = w + 1, h + 1
    im = Image.new('RGBA', (cols * cw + 1, rows * ch + 1), (40, 40, 60, 255))
    px = im.load()
    for g in range(n):
        gx, gy = 1 + (g % cols) * cw, 1 + (g // cols) * ch
        for y in range(h):
            b = data[4 + g * h + y]
            for x in range(w):
                px[gx + x, gy + y] = (255, 255, 255, 255) if b & (0x80 >> x) else (0, 0, 0, 255)
    return im, (w, h, first, last)


def main():
    os.makedirs(OUT, exist_ok=True)
    seen = {}
    for f in sorted(glob.glob(os.path.join(ROOT, 'extracted', '*', '*.LET'))):
        d = open(f, 'rb').read()
        hsh = hashlib.md5(d).hexdigest()[:6]
        name = os.path.splitext(os.path.basename(f))[0]
        arch = os.path.basename(os.path.dirname(f))
        if hsh in seen:
            print(f, '== ', seen[hsh]); continue
        tag = '%s_%s' % (name, arch)
        seen[hsh] = tag
        im, (w, h, a, b) = render(d)
        im = im.resize((im.width * 3, im.height * 3), Image.NEAREST)
        im.save(os.path.join(OUT, tag + '.png'))
        print(tag, 'w=%d h=%d chars 0x%02X-0x%02X' % (w, h, a, b))


if __name__ == '__main__':
    main()
