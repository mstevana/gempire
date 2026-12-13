import sys, os, math
from PIL import Image, ImageDraw
# compose3.py <out.png> <title> <panel> [<panel> ...]   (pass 3: one row of panels at one scale, 300 px per metre)
#   panel = label=path[@span]  path: a multi_shot.gd render (camera fov 20, vertical frame = span m, default 1.76)
#           or ref:<ref_M.png> (refs.py frame, 4x: 152.8 px per metre, bottom row = ground)
# Env PPM (px / m, default 300), PW / PH (panel metres, default 1.9 x 1.8).
PPM = float(os.environ.get('PPM', '300'))
PW = float(os.environ.get('PW', '1.9'))
PH = float(os.environ.get('PH', '1.8'))
out, title = sys.argv[1], sys.argv[2]
w, h = int(PW * PPM), int(PH * PPM)
cells = []
for spec in sys.argv[3:]:
    label, path = spec.split('=', 1)
    cell = Image.new('RGB', (w, h), (110, 125, 140))
    if path.startswith('ref:'):
        r = Image.open(path[4:]).convert('RGBA')
        k = PPM / 152.8
        r = r.resize((max(1, int(r.width * k)), max(1, int(r.height * k))), Image.NEAREST)
        cell.paste(r, ((w - r.width) // 2, h - 8 - r.height), r)
    else:
        span = 1.76
        if '@' in path:
            path, span = path.rsplit('@', 1)
            span = float(span)
        im = Image.open(path).convert('RGB')
        ppm = im.height / span
        k = PPM / ppm
        im = im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS)
        camy = span * 0.47
        gy = int(im.height / 2 + camy * PPM)     # ground line under the model
        cx = im.width // 2
        cell = im.crop((cx - w // 2, gy - h + 8, cx + w // 2, gy + 8))
    d = ImageDraw.Draw(cell)
    d.rectangle((0, 0, w, 16), fill=(40, 44, 52))
    d.text((5, 3), label, fill=(255, 255, 160))
    cells.append(cell)
sheet = Image.new('RGB', (w * len(cells), h + 20), (40, 44, 52))
ImageDraw.Draw(sheet).text((6, 4), title, fill=(255, 255, 255))
for i, c in enumerate(cells):
    sheet.paste(c, (i * w, 20))
sheet.save(out)
