"""Builds the intro animation assets (games/ge/scripts/story/intro_anim.gd) from the original files in ../re.

    python data/images/intro/make_intro.py      (from remake/)

The pictures are written as colour-INDEX images (grey value = palette index 0..23), because the
original animates the palette (fire, laser glow, light flicker, engine lights, credit fades): the
runtime shader maps each index through the current palette. Sources:
  PRES1.CMP (scene 1 background), PRES3.DEC over PRES3.CMP (scene 2, the ship), PRES2.CMP (logo, the
  224x96 cut at 03F1:13EE..145F), PRES1.ANI / PRES3.ANI layers (one cropped LA image per frame, alpha =
  drawn pixels), the credit lines (GO.EXE DS:01C0, drawn in EMPIREB.LET like 03F1:0DC9) and the
  palettes (GO.EXE DS:0090 and DS:0254, the latter brightened x5/4 as 03F1:11B1 does).
Parsers and the CMP decoder come from ../reveng ge/tools/ani2png.py and cmp2png.py.
"""
import os, sys, json, struct
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
RE = os.path.normpath(os.path.join(HERE, '..', '..', '..', '..', 'reveng ge'))
sys.path.insert(0, os.path.join(RE, 'tools'))
from ani2png import parse_ani, parse_dec, Pics, draw_dec, background, FIXE  # noqa: E402
from cmp2png import decode_cmp  # noqa: E402

GO = open(os.path.join(RE, 'exe', 'GO.bin'), 'rb').read()
DS = 0x1A160
PAD = 256  # frames are rendered on a wide canvas so a shifted layer (FORMEC deltaX) is not pre-clipped


def palette(off, bright=False):
    out = []
    for i in range(16):
        c = list(GO[DS + off + 3 * i: DS + off + 3 * i + 3])
        if bright:
            c = [min(63, v * 5 // 4) for v in c]
        out.append(c)
    return out


def cstr(off):
    e = GO.index(b'\0', DS + off)
    return GO[DS + off:e].decode('cp437')


def save_index(buf, w, h, path, alpha=None):
    im = Image.frombytes('L', (w, h), bytes(buf))
    if alpha is not None:
        im = Image.merge('LA', (im, Image.frombytes('L', (w, h), bytes(alpha))))
    im.save(path)


def render_layer(L, pics, stem, li):
    W, H = 320 + 2 * PAD, 200 + 2 * PAD
    frames = []
    for fi, frame in enumerate(L['frames']):
        buf, mask = bytearray(W * H), bytearray(W * H)
        x0, x1, y0, y1 = W, -1, H, -1
        for pc in frame:
            px, sw = pics.surf[pc['pict']]
            l, r, t, b = pics.rects[pc['pict']][pc['rect']]
            px0, py0 = L['posX'] + pc['x'] + PAD, L['posY'] + pc['y'] + PAD
            for yy in range(t, b + 1):
                for xx in range(l, r + 1):
                    c = px[yy * sw + xx]
                    if L['transparent'] and c == 0:
                        continue
                    tx, ty = px0 + xx - l, py0 + yy - t
                    buf[ty * W + tx] = c
                    mask[ty * W + tx] = 255
                    x0, x1, y0, y1 = min(x0, tx), max(x1, tx), min(y0, ty), max(y1, ty)
        w, h = x1 - x0 + 1, y1 - y0 + 1
        cb = bytearray(w * h)
        cm = bytearray(w * h)
        for y in range(h):
            cb[y * w:(y + 1) * w] = buf[(y0 + y) * W + x0:(y0 + y) * W + x1 + 1]
            cm[y * w:(y + 1) * w] = mask[(y0 + y) * W + x0:(y0 + y) * W + x1 + 1]
        name = '%s_L%d_F%02d.png' % (stem, li, fi)
        save_index(cb, w, h, os.path.join(HERE, name), cm)
        frames.append({'file': name, 'x': x0 - PAD, 'y': y0 - PAD})
    return {'name': L['name'], 'frames': frames, 'deltaX': L['deltaX'], 'deltaY': L['deltaY']}


def credits_font():
    d = open(os.path.join(FIXE, 'EMPIREB.LET'), 'rb').read()
    return d[0], d[1], d[2], d[3], d


def draw_text(buf, s, x, y, font):
    w, h, first, last, d = font
    for ch in s.encode('cp437'):
        if first <= ch <= last:
            for row in range(h):
                bits = d[4 + (ch - first) * h + row]
                for col in range(w):
                    if bits & (0x80 >> col) and 0 <= x + col < 320:
                        buf[(y + row) * 320 + x + col] = 16 + row  # 03F1:0EEE: row r -> colour 16+r
        x += w


def main():
    man = {'palettes': {'pres1': palette(0x090), 'pres3': palette(0x254, True)}}
    # scene 1 background and scene 2 decor
    save_index(background('PRES1.LBM'), 320, 200, os.path.join(HERE, 'pres1_bg.png'))
    dec = parse_dec(open(os.path.join(FIXE, 'PRES3.DEC'), 'rb').read())
    save_index(draw_dec(dec, Pics(dec['pictures'])), 320, 200, os.path.join(HERE, 'pres3_bg.png'))
    # logo: PRES2.CMP rect (0,0)-(223,95), later blitted with colour 0 transparent at (45,58)
    px = decode_cmp(open(os.path.join(FIXE, 'PRES2.CMP'), 'rb').read())
    lb = bytearray(224 * 96)
    for y in range(96):
        lb[y * 224:(y + 1) * 224] = px[y * 320:y * 320 + 224]
    save_index(lb, 224, 96, os.path.join(HERE, 'logo.png'), bytes(255 if v else 0 for v in lb))
    man['logo'] = {'file': 'logo.png', 'x': 45, 'y': 58}
    # animation layers
    for fn, stem in (('PRES1.ANI', 'pres1'), ('PRES3.ANI', 'pres3')):
        ani = parse_ani(open(os.path.join(FIXE, fn), 'rb').read())
        pics = Pics(ani['pictures'])
        man[stem] = [render_layer(L, pics, stem, li) for li, L in enumerate(ani['layers'])]
    # credit lines (pairs at DS:01C0, 5 x {far title, far name})
    font = credits_font()
    man['credits'] = []
    for i in range(5):
        o1, _, o2, _ = struct.unpack_from('<4H', GO, DS + 0x1C0 + 8 * i)
        buf = bytearray(320 * 20)
        for s, y in ((cstr(o1), 0), (cstr(o2), 10)):
            draw_text(buf, s, 160 - len(s) * 4, y, font)
        name = 'credits_%d.png' % i
        save_index(buf, 320, 20, os.path.join(HERE, name))
        man['credits'].append(name)
    # SEQ jingle (0B6E:046E with the {sample, repeats} table at DS:0228; samples loaded from DS:0218)
    samples = []
    for i in range(4):
        o, _ = struct.unpack_from('<2H', GO, DS + 0x218 + 4 * i)
        samples.append(os.path.splitext(cstr(o))[0])
    seq, p = [], DS + 0x228
    while True:
        idx, rep = struct.unpack_from('<2h', GO, p)
        p += 4
        if rep <= 0:
            break
        seq += [samples[idx]] * rep
    man['jingle'] = seq
    with open(os.path.join(HERE, 'intro.json'), 'w') as f:
        json.dump(man, f, indent=1)
    print('layers', {k: [(L['name'], len(L['frames'])) for L in man[k]] for k in ('pres1', 'pres3')})
    print('jingle', seq)


if __name__ == '__main__':
    main()
