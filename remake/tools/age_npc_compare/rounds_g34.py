import os, sys, subprocess
from PIL import Image, ImageDraw
# rounds.py <out dir>: npc_pass3 pictures <M>_rounds.png (original | before | r1 | r2 [| r3 ..], front, same scale)
# and sheet_g34.png, from the p3 work folder (multi_shot renders <M>_<tag>_0.png; robots also <M>_orig_*).
here = os.path.dirname(os.path.abspath(__file__))
W = os.path.join(here, 'work', 'p3')
out = sys.argv[1]
os.makedirs(out, exist_ok=True)
sprites = ['GORE', 'GREMLIN', 'MARCHAND', 'MEDUSE', 'MEDUSE2', 'MOTO', 'MOTO2', 'MUTANTE', 'PIEUVRE', 'PIEUVRE2',
           'PRETRE', 'PRETRE2', 'ROBERT', 'ROBOTBM', 'ROBOTBM2', 'ROBY', 'TECHNO', 'TECHNO2', 'TECHNO3', 'TEKNOTE',
           'TORTUE', 'VERS', 'YODA']
robots = ['ROBOT1', 'ROBOT2', 'TOUREL02', 'CERBER']
cells = []
for m in sprites + robots:
    tags = [t for t in ['b', 'r1', 'r2', 'r3', 'r4'] if os.path.exists(f'{W}/{m}_{t}_0.png')]
    lab = {'b': 'before'}
    env = dict(os.environ)
    if m in robots:
        env.update(PPM='200', PW='2.0', PH='1.9')
        panels = [f'original 0=ref_none' ]
        panels = [f'original 0={W}/{m}_orig_0.png@1.9', f'original 35={W}/{m}_orig_35.png@1.9']
        for t in tags:
            panels.append(f'{lab.get(t, "round " + t[1:])} 35={W}/{m}_{t}_35.png@1.9')
    else:
        panels = [f'original=ref:{here}/work/ref_{m}.png']
        for t in tags:
            panels.append(f'{lab.get(t, "round " + t[1:])}={W}/{m}_{t}_0.png')
    dst = f'{out}/{m}_rounds.png'
    subprocess.run([sys.executable, '-I', os.path.join(here, 'compose3.py'), dst, f'{m}: NPC pass 3 (2026-10-11)'] + panels, check=True, env=env)
    cells.append(Image.open(dst))
# sheet: original | before | final, scaled down
rows = []
for c, m in zip(cells, sprites + robots):
    n = 2 if m in sprites else 3
    pw = c.width // (len([1 for _ in range(1)]) or 1)
    rows.append((m, c))
thumbs = []
for m, c in rows:
    k = 0.35
    thumbs.append(c.resize((int(c.width * k), int(c.height * k)), Image.LANCZOS))
cols = 3
tw = max(t.width for t in thumbs)
th = max(t.height for t in thumbs)
r = (len(thumbs) + cols - 1) // cols
sheet = Image.new('RGB', (tw * cols, th * r + 24), (40, 44, 52))
ImageDraw.Draw(sheet).text((6, 6), 'AGE NPC pass 3 (2026-10-11), groups 3 / 4 + polygon robots: original | before | rounds', fill=(255, 255, 255))
for i, t in enumerate(thumbs):
    sheet.paste(t, ((i % cols) * tw, 24 + (i // cols) * th))
sheet.save(f'{out}/sheet_g34.png')
print('ok', len(cells), sheet.size)
