""".ANI / .DEC (intro animation + decor) parser and renderer.

Formats reverse-engineered from GO.EXE (see docs/format_2d.md):
  loadAnim  1876:068D   drawAnimFrame 1876:0000   animFrameBBox 1876:0377   freeAnim 1876:08B9
  loadDecor 19C2:000C   drawDecor     19C2:0374   freeDecor     19C2:02C1
  loadPict  190B:074A  (name.RXY -> rects, name.CMP -> 320 x (maxBottom+1) surface)

Common header:
  u16 unused(0); u16 layerCount; u16 pictCount; pictCount x char[13] names ("X.LBM" -> X.CMP/X.RXY)
  name[0] = full-screen background (DEC: drawn first by drawDecor; ANI: ignored by the loader).
  Empty name (first byte 0) = no picture. Remaining bytes of each 13-byte slot are editor garbage.
ANI layer (39-byte header + 5-byte frame pieces):
  +00 char name[13]  +0D char name2[13]  +1A s16 unk (10)  +1C s16 posX  +1E s16 posY
  +20 s16 deltaX  +22 s16 deltaY  (not used by the drawer)  +24 u8 transparent  +25 s16 frameCount
  piece: u8 pict (bits0-3 pict# 1-based, bits4-5 Y*128, bits6-7 X*128 - sign follows dx/dy)
         u8 rectIndex; s8 dx; s8 dy; u8 flag (1 = another piece follows in this frame,
         0 = last piece of frame, 0xFF = last piece of last frame)
  screen pos = (posX + dx +/- hiX*128, posY + dy +/- hiY*128)
DEC layer (28-byte header + 8-byte planes):
  +00 char name[26]  +1A s16 planeCount; plane: u8 pict(1-based) u8 rectIndex u8 drawOrder(0..9)
  s16 x s16 y u8 transparent.  drawDecor draws the background then planes in drawOrder 0..9.
"""
import os, sys, struct, json
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from cmp2png import decode_cmp, load_palette, read_rxy, EXT, OUT

FIXE = os.path.join(EXT, 'FIXE')
ODIR = os.path.join(OUT, 'intro')


def cstr(b):
    return b.split(b'\0', 1)[0].decode('latin1')


def parse_header(d, be=False):
    """PC files are little-endian with packed 13-byte names; the '_' files in FIXE.STK are the
    68000 (Amiga/ST) originals: big-endian, 14-byte (word-aligned) names and padded structs."""
    e = '>' if be else '<'
    ns = 14 if be else 13
    _, nl, npic = struct.unpack_from(e + '3h', d)
    names = [cstr(d[6 + ns * i: 6 + ns * i + 13]) for i in range(npic)]
    return nl, names, 6 + ns * npic


def parse_ani(d, be=False):
    e = '>' if be else '<'
    nl, names, p = parse_header(d, be)
    layers = []
    for _ in range(nl):
        if be:   # 14+14 names, 5 words, u8 transp + pad, word frameCount = 42 bytes
            L = dict(name=cstr(d[p:p + 13]), name2=cstr(d[p + 14:p + 27]))
            L['unk1A'], L['posX'], L['posY'], L['deltaX'], L['deltaY'] = struct.unpack_from('>5h', d, p + 28)
            L['transparent'] = d[p + 38]
            L['frameCount'] = struct.unpack_from('>h', d, p + 40)[0]
            p += 42
        else:    # 39 bytes
            h = d[p:p + 39]
            L = dict(name=cstr(h[0:13]), name2=cstr(h[13:26]))
            L['unk1A'], L['posX'], L['posY'], L['deltaX'], L['deltaY'] = struct.unpack_from('<5h', h, 0x1A)
            L['transparent'] = h[0x24]
            L['frameCount'] = struct.unpack_from('<h', h, 0x25)[0]
            p += 39
        frames, cur = [], []
        while True:
            pic, rect, dx, dy, flag = struct.unpack_from('<BBbbB', d, p)
            p += 6 if be else 5
            hx, hy = (pic >> 6) & 3, (pic >> 4) & 3
            x = dx + (hx * 128 if dx >= 0 else -hx * 128)
            y = dy + (hy * 128 if dy >= 0 else -hy * 128)
            cur.append(dict(pict=pic & 15, rect=rect, x=x, y=y, raw=[pic, rect, dx, dy, flag]))
            if flag != 1:
                frames.append(cur); cur = []
            if flag == 0xFF:
                break
        L['frames'] = frames
        layers.append(L)
    return dict(pictures=names, layers=layers, size=len(d), parsed=p, bigEndian=be)


def parse_dec(d, be=False):
    nl, names, p = parse_header(d, be)
    layers = []
    for _ in range(nl):
        if be:   # name[28], u16 count; plane = s16 x, s16 y, u8 pict, u8 rect, u8 order, u8 transp
            L = dict(name=cstr(d[p:p + 28]))
            n = struct.unpack_from('>h', d, p + 28)[0]
            p += 30
        else:    # name[26], u16 count; plane = u8 pict, u8 rect, u8 order, s16 x, s16 y, u8 transp
            L = dict(name=cstr(d[p:p + 26]))
            n = struct.unpack_from('<h', d, p + 0x1A)[0]
            p += 0x1C
        planes = []
        for _ in range(n):
            if be:
                x, y, pic, rect, order, tr = struct.unpack_from('>hhBBBB', d, p)
            else:
                pic, rect, order, x, y, tr = struct.unpack_from('<BBBhhB', d, p)
            p += 8
            planes.append(dict(pict=pic, rect=rect, order=order, x=x, y=y, transparent=tr))
        L['planes'] = planes
        layers.append(L)
    return dict(pictures=names, layers=layers, size=len(d), parsed=p, bigEndian=be)


class Pics:
    """Loads pictures by 1-based index from the name table (like 190B:074A)."""
    def __init__(self, names):
        self.surf, self.rects = {}, {}
        for i, n in enumerate(names):
            if i == 0 or not n:
                continue
            base = n[:-4] if '.' in n else n
            px = decode_cmp(open(os.path.join(FIXE, base + '.CMP'), 'rb').read())
            self.surf[i] = (px, 320)
            self.rects[i] = read_rxy(os.path.join(FIXE, base + '.RXY'))[1]


def blit(dst, src, rect, x, y, transparent):
    px, sw = src
    l, r, t, b = rect
    for yy in range(t, b + 1):
        ty = y + yy - t
        if not 0 <= ty < 200:
            continue
        row = yy * sw
        for xx in range(l, r + 1):
            tx = x + xx - l
            if not 0 <= tx < 320:
                continue
            c = px[row + xx]
            if transparent and c == 0:
                continue
            dst[ty * 320 + tx] = c


def background(name):
    if not name:
        return bytearray(64000)
    base = name[:-4] if '.' in name else name
    return bytearray(decode_cmp(open(os.path.join(FIXE, base + '.CMP'), 'rb').read()))


def draw_dec(dec, pics):
    buf = background(dec['pictures'][0])
    for L in dec['layers']:
        for order in range(10):
            for pl in L['planes']:
                if pl['order'] == order and pl['pict'] >= 1:
                    blit(buf, pics.surf[pl['pict']], pics.rects[pl['pict']][pl['rect']],
                         pl['x'], pl['y'], pl['transparent'])
    return buf


def draw_frame(buf, L, frame, pics):
    for pc in L['frames'][frame]:
        blit(buf, pics.surf[pc['pict']], pics.rects[pc['pict']][pc['rect']],
             L['posX'] + pc['x'], L['posY'] + pc['y'], L['transparent'])


def save(buf, pal, path, scale=1):
    im = Image.frombytes('P', (320, 200), bytes(buf))
    im.putpalette(pal + [0] * (768 - len(pal)))
    im.save(path)
    return im


def sheet(images, labels, path, cols=6):
    from PIL import ImageDraw
    rows = (len(images) + cols - 1) // cols
    m = Image.new('RGB', (cols * 322, rows * 212), (60, 0, 60))
    dr = ImageDraw.Draw(m)
    for i, (im, lb) in enumerate(zip(images, labels)):
        x, y = (i % cols) * 322, (i // cols) * 212
        m.paste(im.convert('RGB'), (x, y + 11))
        dr.text((x + 2, y), lb, fill=(255, 255, 0))
    m.save(path)


def main():
    os.makedirs(ODIR, exist_ok=True)
    dump = {}
    # --- PRES3.DEC decor
    for fn in ['PRES3.DEC', '_PRES3.DEC']:
        dump[fn] = parse_dec(open(os.path.join(FIXE, fn), 'rb').read(), fn.startswith('_'))
    for fn in ['PRES1.ANI', 'PRES3.ANI', '_PRES1.ANI', '_PRES3.ANI']:
        dump[fn] = parse_ani(open(os.path.join(FIXE, fn), 'rb').read(), fn.startswith('_'))
    with open(os.path.join(ODIR, 'intro_anim.json'), 'w') as f:
        json.dump(dump, f, indent=1)

    pal1 = load_palette('go_pres1')
    pal3 = load_palette('go_pres3')
    dec = dump['PRES3.DEC']
    decbuf = draw_dec(dec, Pics(dec['pictures']))
    save(decbuf, pal3, os.path.join(ODIR, 'PRES3_decor.png'))

    scenes = [('PRES1.ANI', lambda: background('PRES1.LBM'), pal1),
              ('PRES3.ANI', lambda: bytearray(decbuf), pal3)]
    for fn, bg, pal in scenes:
        ani = dump[fn]
        pics = Pics(ani['pictures'])
        ims, labels = [], []
        for li, L in enumerate(ani['layers']):
            for fi in range(len(L['frames'])):
                buf = bg()
                draw_frame(buf, L, fi, pics)
                name = '%s_L%d_F%02d.png' % (fn[:-4], li, fi)
                ims.append(save(buf, pal, os.path.join(ODIR, name)))
                labels.append('%s L%d %s F%d' % (fn[:-4], li, L['name'], fi))
        sheet(ims, labels, os.path.join(ODIR, fn[:-4] + '_sheet.png'))
        print(fn, [(L['name'], len(L['frames']), L['frameCount']) for L in ani['layers']],
              'parsed %d/%d bytes' % (ani['parsed'], ani['size']))
    for fn in ['_PRES1.ANI', '_PRES3.ANI', '_PRES3.DEC']:
        print(fn, 'parsed %d/%d' % (dump[fn]['parsed'], dump[fn]['size']))
    print('PRES3.DEC', [(L['name'], len(L['planes'])) for L in dec['layers']],
          'parsed %d/%d' % (dec['parsed'], dec['size']))


if __name__ == '__main__':
    main()
