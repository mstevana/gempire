import json, sys, os
from PIL import Image, ImageDraw
# NPC pass 3, groups 1 / 2 (models_age_g1_beings.gd / models_age_g2_beings.gd; group 3 / 4: rounds_g34.py).
#   rounds_g12.py <sprites dir> <work dir> <out.png> <MODEL> <tag:label,tag:label,...> [poses_tag]
# Renders come from views.tscn (<work>/<M>_<tag>_front.png, _q34.png, _poses.png). Row 1: the F2 close frame
# (bottom-centre on the ground, its metres size) | each tag's front render; row 2: the frame | each tag's 3/4 render
# (views.gd: 6 m, fov 21 -> 2.224 m of view height at the model, eye 1.0 m); optional row 3: the pose strip of
# `poses_tag` (original billboard + idle, move, wind-up, hit, death). NPC_PPM = output pixels per metre (210).
#   rounds_g12.py --sheet <sprites dir> <work dir> <out.png> <before_tag> <after_tag> M,M,...
# The contact sheet (original | before | after per model, 3 columns; npc_pass3/sheet_g12.png: r0 fin, NPC_PPM 110).
VIEW_H = 2.224
EYE = 1.0
PPM = float(os.environ.get("NPC_PPM", "210"))
CW, CH = int(2.2 * PPM), int(2.05 * PPM)
GY = CH - int(0.06 * PPM)       # ground line in the cell


def ref_img(sprites, model):
    d = json.load(open(os.path.join(sprites, 'sprites.json')))['sprites'][model + '.3D']
    f0 = d['frames'][0]
    mpp = f0['max_depth'] / 200.0 / 16.0
    ref = Image.open(os.path.join(sprites, f0['png'])).convert('RGBA')
    return ref.resize((round(ref.width * mpp * PPM), round(ref.height * mpp * PPM)), Image.NEAREST)


def cell_ref(ref):
    c = Image.new('RGB', (CW, CH), (110, 125, 140))
    c.paste(ref, ((CW - ref.width) // 2, GY - ref.height), ref)
    return c


def cut(path):
    im = Image.open(path).convert('RGB')
    k = PPM / (im.height / VIEW_H)
    im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    gy = im.height / 2 + EYE * PPM
    cx = im.width / 2
    return im.crop((int(cx - CW / 2), int(gy - GY), int(cx - CW / 2) + CW, int(gy - GY) + CH))


def rounds(sprites, work, out, model, tags, poses=None):
    ref = ref_img(sprites, model)
    tl = [t.split(':', 1) for t in tags.split(',')]
    W = CW * (1 + len(tl))
    H = 24 + 2 * (CH + 18)
    strip = None
    if poses:
        p = Image.open(os.path.join(work, f'{model}_{poses}_poses.png')).convert('RGB')
        p = p.resize((W, round(p.height * W / p.width)), Image.LANCZOS)
        strip = p.crop((0, int(p.height * 0.22), W, int(p.height * 0.8)))
        H += strip.height + 18
    sheet = Image.new('RGB', (W, H), (40, 44, 52))
    dr = ImageDraw.Draw(sheet)
    dr.text((6, 6), f'{model}: original F2 close frame | ' + ' | '.join(l for _, l in tl) + '  (same metres scale; row 2 = 3/4 view)', fill=(255, 255, 160))
    y = 24
    for view, name in (('front', 'front'), ('q34', '3/4 (35 deg)')):
        dr.text((6, y + 2), name, fill=(200, 220, 255))
        y += 18
        for i, c in enumerate([cell_ref(ref)] + [cut(os.path.join(work, f'{model}_{t}_{view}.png')) for t, _ in tl]):
            sheet.paste(c, (i * CW, y))
        y += CH
    if strip:
        dr.text((6, y + 2), 'in-engine: original billboard | idle, move, wind-up, hit, death (' + poses + ')', fill=(200, 220, 255))
        sheet.paste(strip, (0, y + 18))
    sheet.save(out)
    return sheet


if sys.argv[1] == '--sheet':
    sprites, work, out, before, after, models = sys.argv[2:8]
    cells = [rounds(sprites, work, out + '.tmp.png', m, f'{before}:before,{after}:after') for m in models.split(',')]
    os.remove(out + '.tmp.png')
    W = max(c.width for c in cells); H = max(c.height for c in cells); cols = 3
    o = Image.new('RGB', (W * cols, H * ((len(cells) + cols - 1) // cols) + 30), (40, 44, 52))
    ImageDraw.Draw(o).text((8, 8), 'AGE NPC pass 3 (2026-10-11), groups 1/2: original F2 close frame | before | after (front row, 3/4 row; same metres scale)', fill=(255, 255, 255))
    for i, c in enumerate(cells):
        o.paste(c, ((i % cols) * W, 30 + (i // cols) * H))
    o.save(out)
    print('ok', out, o.size)
else:
    sprites, work, out, model, tags = sys.argv[1:6]
    s = rounds(sprites, work, out, model, tags, sys.argv[6] if len(sys.argv) > 6 else None)
    print('ok', out, s.size)
