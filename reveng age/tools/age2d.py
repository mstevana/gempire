"""Advanced Galactic Empire: convert all 2D assets to PNG.

Outputs (reveng age/assets/images/):
  <ARCH>/<NAME>.png              full 320x200 sheets (IMS 256-colour, CMP 16-colour)
  sprites/<NAME>/<NN>.png        RXY rectangles cut out of the sheets (colour 0 transparent)
  scenes/<ANI>_decor.png         DEC composites
  scenes/<ANI>_<layer>.png       one strip per ANI layer (all frames, cropped to the layer bbox)
  fonts/EMPIRE8.png              font sheet
  palettes.txt                   which palette was used for which image

Formats (see docs/format_2d_av.md):
  IMS/CLT -> tools/ims2png.py; CMP = GE 4-bit RLE (reveng ge/tools/cmp2png.py, unchanged);
  ANI/DEC parsed with reveng ge/tools/ani2png.py (unchanged, little-endian layout).
"""
import os, sys, glob, struct
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
EXT = os.path.join(ROOT, 'extracted')
OUT = os.path.join(ROOT, 'assets', 'images')
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(os.path.dirname(ROOT), 'reveng ge', 'tools'))
import ims2png
from cmp2png import decode_cmp            # GE decoder, used as is
from ani2png import parse_ani, parse_dec  # GE parsers, used as is
from let2png import render as render_let

INTRO_BIN = os.path.join(ROOT, 'exe', 'INTRO.bin')
INTRO_DS = 0x1EE4 * 16


def find(name):
    hits = glob.glob(os.path.join(EXT, '*', name))
    return hits[0] if hits else None


def clt(name):
    return ims2png.load_clt(find(name))


def pal16_from_exe(off):
    d = open(INTRO_BIN, 'rb').read()[INTRO_DS + off: INTRO_DS + off + 48]
    p = [tuple(min(255, (d[i * 3 + k] & 63) * 255 // 63) for k in range(3)) for i in range(16)]
    return p + [(0, 0, 0)] * 240


# Palette per sheet (base name without extension). IMS pairs with the CLT of the same name when it
# exists; the rest is from the code (EMPIRE loads 2OMPTEUR.CLT before DOCS.STK; BMP_6nn sheets are
# drawn over 2S6_nn) or by archive grouping (world CMP sprite sheets -> JOUR_<planet>.CLT).
IMS_PAL = {
    '2OM': '2OMODO.CLT', '2OMPTEUR': '2OMPTEUR.CLT',
    '2CARTES': '2OMPTEUR.CLT', '2CRANDOC': '2OMPTEUR.CLT', '2ORMEC': '2OMPTEUR.CLT',
    '2ORMEC2': '2OMPTEUR.CLT', '2SYSTEME': '2OMPTEUR.CLT',
    '2BAR00': '2S6_00.CLT', '2BAR01': '2S6_00.CLT', '2USINEA': '2S6_01.CLT', '2USINEB': '2S6_01.CLT',
    '2PALAISB': '2S6_02.CLT', '2ELPRISO': '2S6_03.CLT', '2EGLISEB': '2S6_04.CLT',
}
CMP_PLANET = {  # archive order: sprites listed with the M<p>_nn files of that planet
    1: ['1MOND1', '1HDOUANE', '1BTECHNO', '1HFISH', '1HFOURBE', '1BMOTO', '1BMARCH', '1BROBERT',
        '1BGREMLI', '1HPRETRE', '1BPIEU', '1BMEDUSE', '1HCRABE', '1HGORE', '1BTEKNOT', '1BBONZE'],
    2: ['1MOND', '1BALIEN', '1BCHEFSO', '1HMUTANT', '1HROBOBM', '1BBOSSU', '1HBOUYON', '1HVERS'],
    4: ['1MOND2', '1HYODA', '1BESCAR', '1BCRAPO', '1HCLOPOR', '1BTORTUE', '1MOND2B', '1MOND2C', '1BROBY'],
}


def ims_palette(base):
    if base in IMS_PAL:
        return IMS_PAL[base]
    if find(base + '.CLT'):
        return base + '.CLT'
    return None


def cmp_palette(base):
    if base.startswith('GRILLE'):
        return 'INTRO DS:00C2 (16 colours)'
    if base == '1SAVING':
        return '2OMPTEUR.CLT'
    for p, names in CMP_PLANET.items():
        if base in names:
            return 'JOUR_%d.CLT' % p
    return None


def palette(desc):
    if desc is None:
        return ims2png.load_clt(None)
    if desc.startswith('INTRO DS:'):
        return pal16_from_exe(int(desc[9:13], 16))
    return clt(desc)


def read_rxy(path):
    d = open(path, 'rb').read()
    n = struct.unpack_from('<H', d)[0]
    return [struct.unpack_from('<hhhh', d, 2 + 8 * i) for i in range(n)]


def rxy_for(base):
    """Sheet base name -> RXY. The engine names pictures 1XXX (CMP+RXY); in VGA the loader replaces
    the first character by '2' and the extension by .IMS (INTRO 1049:036A)."""
    for cand in ['1' + base[1:], base]:
        p = find(cand + '.RXY')
        if p:
            return p
    for p in glob.glob(os.path.join(EXT, '*', '*.RXY')):
        b = os.path.basename(p)[:-4]
        if b[1:] == base[1:] and not b.startswith('ZONE'):
            return p
    return None


def img(pix, pal, transparent=False):
    im = Image.new('P', (320, 200)); im.putdata(pix[:64000])
    im.putpalette([c for rgb in pal for c in rgb])
    if transparent:
        im.info['transparency'] = 0
    return im


SHEETS = {}  # base -> (pixels, palette)


def load_sheet(base):
    """base = name as the game asks for it (with 1/2/other first char); returns (pix, pal, src)."""
    if base in SHEETS:
        return SHEETS[base]
    r = None
    p = find('2' + base[1:] + '.IMS')
    if p:
        b = os.path.basename(p)[:-4]
        r = (ims2png.decode_ims(open(p, 'rb').read()), palette(ims_palette(b)), b)
    else:
        p = find(base + '.CMP')
        if p:
            r = (bytes(decode_cmp(open(p, 'rb').read())), palette(cmp_palette(base)), base)
    SHEETS[base] = r
    return r


def blit(dst, pix, rect, x, y, transparent):
    l, r, t, b = rect
    for yy in range(t, b + 1):
        ty = y + yy - t
        if not 0 <= ty < 200 or not 0 <= yy < 200:
            continue
        for xx in range(l, r + 1):
            tx = x + xx - l
            if not 0 <= tx < 320 or not 0 <= xx < 320:
                continue
            c = pix[yy * 320 + xx]
            if transparent and c == 0:
                continue
            dst[ty * 320 + tx] = c


def main():
    os.makedirs(OUT, exist_ok=True)
    log = []
    # ---- full sheets
    for p in sorted(glob.glob(os.path.join(EXT, '*', '*.IMS')) + glob.glob(os.path.join(EXT, '*', '*.CMP'))):
        arch = os.path.basename(os.path.dirname(p)); base = os.path.basename(p)[:-4]
        if p.endswith('.IMS'):
            pix = ims2png.decode_ims(open(p, 'rb').read()); pd = ims_palette(base)
        else:
            pix = bytes(decode_cmp(open(p, 'rb').read())); pd = cmp_palette(base)
        od = os.path.join(OUT, arch); os.makedirs(od, exist_ok=True)
        img(pix, palette(pd)).save(os.path.join(od, base + '.png'))
        log.append('%s/%s.%s  palette=%s' % (arch, base, p[-3:], pd))
        rx = rxy_for(base)
        if rx and not os.path.basename(rx).startswith('1S'):
            rects = read_rxy(rx)
            sd = os.path.join(OUT, 'sprites', base); os.makedirs(sd, exist_ok=True)
            full = img(pix, palette(pd), True).convert('RGBA')
            px = full.load()
            for y in range(200):
                for x in range(320):
                    if pix[y * 320 + x] == 0:
                        px[x, y] = (0, 0, 0, 0)
            with open(os.path.join(sd, '_rects.txt'), 'w') as f:
                f.write('# from %s: idx left right top bottom\n' % os.path.basename(rx))
                for i, (l, r, t, b) in enumerate(rects):
                    f.write('%d %d %d %d %d\n' % (i, l, r, t, b))
                    if r >= l and b >= t and l >= 0 and t >= 0:
                        full.crop((l, t, min(r, 319) + 1, min(b, 199) + 1)).save(os.path.join(sd, '%02d.png' % i))
            log.append('    sprites %d from %s' % (len(rects), os.path.basename(rx)))
    # ---- ANI / DEC scenes
    sd = os.path.join(OUT, 'scenes'); os.makedirs(sd, exist_ok=True)
    for p in sorted(glob.glob(os.path.join(EXT, '*', '*.DEC'))) + sorted(glob.glob(os.path.join(EXT, '*', '*.ANI'))):
        base = os.path.basename(p)[:-4]; ext = p[-3:]
        d = open(p, 'rb').read()
        a = (parse_ani if ext == 'ANI' else parse_dec)(d)
        pics = {}
        for i, n in enumerate(a['pictures']):
            if i and n:
                nb = n.split('.')[0]
                sh = load_sheet(nb)
                rx = rxy_for(nb if sh is None else sh[2])
                pics[i] = (sh, read_rxy(rx) if rx else [])
        pal = next((v[0][1] for v in pics.values() if v[0]), palette(None))
        # background: picture slot 0, else the 2D room 2S6_nn for BMP_6nn, else the DEC composite
        bgname = a['pictures'][0].split('.')[0]
        bg = None
        if bgname:
            sh = load_sheet(bgname)
            if sh: bg = bytearray(sh[0]); pal = sh[1]
        if bg is None and base.startswith('BMP_'):
            sh = load_sheet('2S%s_%s' % (base[4], base[5:7]))
            if sh: bg = bytearray(sh[0]); pal = sh[1]
        if bg is None and base.startswith('2') and ext == 'ANI' and os.path.exists(os.path.join(sd, base + '_decor.png')):
            bg = bytearray(Image.open(os.path.join(sd, base + '_decor.png')).tobytes())
        if bg is None:
            bg = bytearray(64000)
        if ext == 'DEC':
            buf = bytearray(bg)
            for L in a['layers']:
                for order in range(10):
                    for pl in L['planes']:
                        if pl['order'] == order and pl['pict'] in pics and pics[pl['pict']][0]:
                            sh, rects = pics[pl['pict']]
                            if pl['rect'] < len(rects):
                                blit(buf, sh[0], rects[pl['rect']], pl['x'], pl['y'], pl['transparent'])
            img(bytes(buf), pal).save(os.path.join(sd, base + '_decor.png'))
            log.append('scene %s.DEC: %d layers, pictures %s' % (base, len(a['layers']), a['pictures']))
            continue
        img(bytes(bg), pal).save(os.path.join(sd, base + '_bg.png'))
        for li, L in enumerate(a['layers']):
            frames = []
            for fr in L['frames']:
                buf = bytearray(bg)
                for pc in fr:
                    if pc['pict'] in pics and pics[pc['pict']][0]:
                        sh, rects = pics[pc['pict']]
                        if pc['rect'] < len(rects):
                            blit(buf, sh[0], rects[pc['rect']], L['posX'] + pc['x'], L['posY'] + pc['y'], L['transparent'])
                frames.append(buf)
            if not frames:
                continue
            # bbox of all differences to the background
            xs, ys = [], []
            for buf in frames:
                for i in range(64000):
                    if buf[i] != bg[i]:
                        xs.append(i % 320); ys.append(i // 320)
            if not xs:
                continue
            x0, x1, y0, y1 = max(0, min(xs) - 2), min(319, max(xs) + 2), max(0, min(ys) - 2), min(199, max(ys) + 2)
            w, h = x1 - x0 + 1, y1 - y0 + 1
            cols = max(1, min(len(frames), 1200 // (w + 1)))
            rows = (len(frames) + cols - 1) // cols
            strip = Image.new('RGB', (cols * (w + 1), rows * (h + 1)), (255, 0, 255))
            for k, buf in enumerate(frames):
                im = img(bytes(buf), pal).convert('RGB').crop((x0, y0, x1 + 1, y1 + 1))
                strip.paste(im, ((k % cols) * (w + 1), (k // cols) * (h + 1)))
            safe = ''.join(c if c.isalnum() else '_' for c in L['name'])
            strip.save(os.path.join(sd, '%s_L%02d_%s.png' % (base, li, safe)))
        log.append('scene %s.ANI: %s' % (base, ', '.join('%s(%d)' % (L['name'], len(L['frames'])) for L in a['layers'])))
    # ---- font
    fd = os.path.join(OUT, 'fonts'); os.makedirs(fd, exist_ok=True)
    im, (w, h, f0, f1) = render_let(open(find('EMPIRE8.LET'), 'rb').read())
    im.resize((im.width * 3, im.height * 3), Image.NEAREST).save(os.path.join(fd, 'EMPIRE8.png'))
    log.append('font EMPIRE8.LET %dx%d chars 0x%02X-0x%02X' % (w, h, f0, f1))
    open(os.path.join(OUT, 'palettes.txt'), 'w').write('\n'.join(log) + '\n')
    print('\n'.join(log))


if __name__ == '__main__':
    main()
