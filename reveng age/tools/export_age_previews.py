"""AGE export: quick-look contact sheets in export/previews/ (models with VGA colours and gradient faces,
sprite models, world maps, 2D rooms, day/night strips). Called by export_age.py (step previews)."""
import glob, math, os
from export_age import OUT, EXT, ext, out, rjson, clt8


def _font(size):
    from PIL import ImageFont
    try:
        return ImageFont.truetype('arial.ttf', size)
    except Exception:
        return ImageFont.load_default()


def shade_index(g, row):
    s = {'row_div2': row // 2, 'row_div4': row // 4, 'reverse': 15 - row // 2}.get(g['mode'])
    if s is None:                                  # ping-pong 0..15..0
        k = (row // 2) % 30
        s = k if k < 16 else 30 - k
    return g['ramp_base'] + max(0, min(15, s))


def draw_model(img, m, box, pal, yaw=35, pitch=25):
    from PIL import Image, ImageDraw
    x0, y0, x1, y1 = box
    V = m['vertices']
    if not V:
        return
    a, b = math.radians(yaw), math.radians(pitch)
    ca, sa, cb, sb = math.cos(a), math.sin(a), math.cos(b), math.sin(b)

    def proj(v):
        x, y, z = v[0], -v[1], -v[2]
        x, z = x * ca - z * sa, x * sa + z * ca
        y, z = y * cb - z * sb, y * sb + z * cb
        return x, y, z
    P = [proj(v) for v in V]
    xs = [p[0] for p in P]; ys = [p[1] for p in P]
    sc = min((x1 - x0 - 10) / max(max(xs) - min(xs), 1), (y1 - y0 - 26) / max(max(ys) - min(ys), 1))
    cx = (x0 + x1) / 2 - (max(xs) + min(xs)) / 2 * sc
    cy = (y0 + y1 - 16) / 2 + (max(ys) + min(ys)) / 2 * sc
    faces = []
    for f in m['faces']:
        idx = f['idx']
        if not idx or any(k >= len(P) for k in idx):
            continue
        faces.append((sum(P[k][2] for k in idx) / len(idx), f))
    faces.sort(key=lambda t: -t[0])
    dr = ImageDraw.Draw(img)
    for _, f in faces:
        pts = [(cx + P[k][0] * sc, cy - P[k][1] * sc) for k in f['idx']]
        if len(pts) < 3:
            dr.line(pts, fill=pal[f['colour'] if f['colour'] < 16 else shade_index(f['gradient'], 8)], width=1)
            continue
        if not f['gradient']:
            dr.polygon(pts, fill=pal[f['colour']])
            continue
        top = int(min(p[1] for p in pts)); bot = int(max(p[1] for p in pts)) + 1
        left = int(min(p[0] for p in pts)); right = int(max(p[0] for p in pts)) + 1
        w, h = max(1, right - left), max(1, bot - top)
        mask = Image.new('L', (w, h), 0)
        ImageDraw.Draw(mask).polygon([(p[0] - left, p[1] - top) for p in pts], fill=255)
        grad = Image.new('RGB', (w, h))
        gp = grad.load()
        for yy in range(h):
            c = pal[shade_index(f['gradient'], int(yy * 200 / max(1, (y1 - y0))))]
            for xx in range(w):
                gp[xx, yy] = c
        img.paste(grad, (left, top), mask)


def models_sheet():
    from PIL import Image, ImageDraw
    mj = rjson(out('models', 'models.json'))['models']
    sj = rjson(out('sprites', 'sprites.json'))['sprites']
    pal = clt8(ext('WORLD', 'JOUR_1.CLT'))
    items = sorted(mj.items())
    cols, cw, ch = 14, 150, 130
    rows = (len(items) + cols - 1) // cols
    img = Image.new('RGB', (cols * cw, rows * ch + 30), (24, 24, 30))
    dr = ImageDraw.Draw(img)
    f = _font(11)
    dr.text((6, 6), 'AGE models (%d): polygon models in JOUR_1 colours with gradient faces; sprite models show slot 0'
            % len(items), fill=(255, 255, 255), font=_font(14))
    for i, (n, m) in enumerate(items):
        x, y = (i % cols) * cw, 30 + (i // cols) * ch
        if m['kind'] == 'polygon':
            draw_model(img, m, (x, y, x + cw, y + ch), pal)
            lab = '%s %dv %df' % (n, len(m['vertices']), len(m['faces']))
        else:
            s = sj[n]
            fr = next((q for q in s['frames'] if q), None)
            if fr:
                im = Image.open(out('sprites', fr['png'])).convert('RGBA')
                k = min((cw - 10) / im.width, (ch - 26) / im.height, 3)
                im = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.NEAREST)
                img.paste(im, (x + (cw - im.width) // 2, y + (ch - 16 - im.height) // 2), im)
            lab = '%s sprite' % n
            dr.rectangle([x + 1, y + 1, x + cw - 2, y + ch - 2], outline=(60, 140, 60))
        dr.text((x + 3, y + ch - 15), lab, fill=(255, 255, 255), font=f)
    img.save(out('previews', 'models_sheet.png'))


def sprites_sheet():
    from PIL import Image, ImageDraw
    sj = rjson(out('sprites', 'sprites.json'))['sprites']
    items = sorted(sj.items())
    rowh = 80
    img = Image.new('RGB', (1100, 30 + rowh * len(items)), (24, 24, 30))
    dr = ImageDraw.Draw(img); f = _font(11)
    dr.text((6, 6), 'AGE sprite models: the 8 distance slots (frame PNGs, x2), band sheet composed in', fill=(255, 255, 255),
            font=_font(14))
    for r, (n, s) in enumerate(items):
        y = 30 + r * rowh
        dr.text((4, y + 4), n, fill=(255, 255, 255), font=f)
        dr.text((4, y + 18), '%s %s' % (s['sheet'], s['band_sheet'] or ''), fill=(150, 200, 150), font=f)
        x = 130
        for fr in s['frames']:
            if not fr:
                continue
            im = Image.open(out('sprites', fr['png'])).convert('RGBA')
            im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
            if im.height > rowh - 14:
                k = (rowh - 14) / im.height
                im = im.resize((max(1, int(im.width * k)), rowh - 14), Image.NEAREST)
            img.paste(im, (x, y + rowh - 12 - im.height), im)
            dr.text((x, y + rowh - 12), '<%d' % fr['max_depth'], fill=(180, 180, 180), font=f)
            x += im.width + 8
    img.save(out('previews', 'sprites_sheet.png'))


def world_maps():
    import world3dw_age as W
    for p in sorted(glob.glob(out('worlds', '*.json'))):
        w = rjson(p)
        if 'objects' not in w:
            continue
        name = os.path.basename(p)[:-5]
        wm = dict(w); wm['ground_polygons'] = w['polylines']
        pal, _ = W.palette_for(name)
        W.draw_map(wm, out('previews', 'worlds', name + '_map.png'), pal)


def rooms_sheet():
    from PIL import Image, ImageDraw
    rooms = sorted(glob.glob(out('rooms', '2S*.png')))
    img = Image.new('RGB', (3 * 320, ((len(rooms) + 2) // 3) * 215), (24, 24, 30))
    dr = ImageDraw.Draw(img); f = _font(12)
    for i, p in enumerate(rooms):
        x, y = (i % 3) * 320, (i // 3) * 215
        img.paste(Image.open(p).convert('RGB'), (x, y))
        lv = 'M' + os.path.basename(p)[2:6]
        rj = out('rooms', lv + '.json')
        if os.path.exists(rj):
            r = rjson(rj)
            for h in r['hotspots']:
                l, rr, t, b = h['rect_lrtb']
                dr.rectangle([x + abs(l), y + t, x + abs(rr), y + b], outline=(255, 220, 0))
                dr.text((x + abs(l) + 2, y + t + 1), str(h['index']), fill=(255, 220, 0), font=f)
        dr.text((x + 4, y + 201), lv, fill=(255, 255, 255), font=f)
    img.save(out('previews', 'rooms_sheet.png'))


def step_previews():
    models_sheet()
    sprites_sheet()
    world_maps()
    rooms_sheet()
    print('previews: models_sheet.png, sprites_sheet.png, rooms_sheet.png, worlds/*_map.png')
