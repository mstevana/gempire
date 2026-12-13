import subprocess, sys, os
from PIL import Image, ImageDraw
# final.py <out_dir> [MODEL,MODEL,...]: per-model pictures age_npc_<m>.png + age_npc_sheet.png from the work folder
# (NPC_WORK, default tools/age_npc_compare/work: ref_<M>.png from refs.py, r_<M>_{before,after}.png from shot.sh)
here = os.path.dirname(os.path.abspath(__file__))
src = os.environ.get('NPC_WORK', os.path.join(here, 'work'))
out = sys.argv[1]
names = ['CHEFSOLD', 'DOUANIER', 'DOUANE2', 'MARCHAND', 'FOURBE', 'FOURBE2', 'TECHNO', 'TECHNO2', 'TECHNO3',
         'PRETRE', 'PRETRE2', 'TORTUE', 'GORE']
if len(sys.argv) > 2:
    names = sys.argv[2].split(',')
py = sys.executable
cells = []
for n in names:
    args = [py, '-I', os.path.join(here, 'compose.py'), f'{src}/ref_{n}.png', f'{src}/r_{n}_after.png', f'{out}/age_npc_{n.lower()}.png', n]
    b = f'{src}/r_{n}_before.png'
    if os.path.exists(b):
        args.append(b)
    subprocess.run(args, check=True)
    cells.append(Image.open(f'{out}/age_npc_{n.lower()}.png'))
# contact sheet: original | after (+ before when present) per model, 2 columns
W = max(c.width for c in cells)
H = max(c.height for c in cells)
cols = 2
rows = (len(cells) + cols - 1) // cols
sheet = Image.new('RGB', (W * cols, H * rows + 30), (40, 44, 52))
d = ImageDraw.Draw(sheet)
d.text((8, 8), 'AGE NPC model pass (2026-10-08): original F2 frame | remake before | remake after', fill=(255, 255, 255))
for i, c in enumerate(cells):
    sheet.paste(c, ((i % cols) * W, 30 + (i // cols) * H))
sheet.save(f'{out}/age_npc_sheet.png')
print('ok', sheet.size)
