import sys
from PIL import Image, ImageDraw
# compose.py <ref.png> <render.png> <out.png> <label> [before.png]
# render: camera at (0, 0.75, -5) looking at (0, 0.75, 0), fov 20, 1600x900 -> px/m = 450 / (5 * tan(10 deg))
import math
ref, ren, out, label = sys.argv[1:5]
before = sys.argv[5] if len(sys.argv) > 5 else None
S = 4                                 # ref upscale (the refs are 4x already)
ppm_ref = 38.2 * S / 1.0              # 66 px = 1.73 m at 1x
r = Image.open(ref).convert('RGBA')


def cut(path):
    im = Image.open(path).convert('RGB')
    ppm = (im.height / 2) / (5 * math.tan(math.radians(10)))
    k = ppm_ref / ppm
    im = im.resize((int(im.width * k), int(im.height * k)), Image.LANCZOS)
    gy = int(im.height / 2 + 0.85 * ppm_ref)
    h = int(1.75 * ppm_ref)
    w = int(1.9 * ppm_ref)
    cx = im.width // 2 + int(0.735 * ppm_ref)
    return im.crop((cx - w // 2, gy - h, cx + w // 2, gy + 6))


panels = [cut(ren)]
if before:
    panels.insert(0, cut(before))
h = panels[0].height
w = panels[0].width
cols = 1 + len(panels)
sheet = Image.new('RGB', (w * cols, h + 22), (70, 80, 95))
cell = Image.new('RGB', (w, h), (110, 125, 140))
cell.paste(r, ((w - r.width) // 2, h - 6 - r.height), r)
sheet.paste(cell, (0, 22))
for i, p in enumerate(panels):
    sheet.paste(p, (w * (i + 1), 22))
d = ImageDraw.Draw(sheet)
names = ['original (F2 frame)'] + (['remake before', 'remake after'] if before else ['remake'])
for i, n in enumerate(names):
    d.text((w * i + 6, 5), label + ': ' + n, fill=(255, 255, 160))
sheet.save(out)
