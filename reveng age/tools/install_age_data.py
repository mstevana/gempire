#!/usr/bin/env python3
"""Copy the AGE export (reveng age/export/) into the remake: remake/games/age/data/.

usage:  python tools/install_age_data.py            (or: python tools/export_age.py install)

The remake reads AGE's data at run time from games/age/data/ (GameDefinition.data_dir of games/age/game.tres),
as GE's lives in remake/data/. This step is the only writer into remake/; the export itself never writes there.
Run it after any export step that changed something the remake uses, then re-import in Godot
(`godot --headless --path remake --import`).

Copied (folder -> what the remake uses it for):
  models/         raw .3D / .3DB (Model3D parses the raw files; v5 branch) + models.json, _data_stl_order.txt
  worlds/         the 17 .3DW decodes (WorldLoader) + obj_catalogue.json
  levels/         ALL.json (AgeState global items), M?_??.json logic (triggers, scripts, NPCs, strings), opcodes,
                  travel graph, story vars (the *_script.txt listings are left out)
  palettes/       palettes.json (CLT), daynight.json (AgePalette)
  sprites/        sprites.json + per-model distance frames (SpriteBillboard) + sheets
  dialogue/       DIALOG{A..E}.json (SAY queue)
  rooms/          the 2D rooms (backdrops, hotspots, animation strips)
  images/ fonts/  2D sheets with palettes, the 6x8 font (cockpit 2OM, docs, rooms)
  docs_computer/  the documentation computer pages and screens
  sounds/         the in-game and intro WAVs + sounds.json
  text/           strings per language
Left out: video/ (20 MB of IMD frames, the logo video is not used yet), music/ (intro songs only; AGE has no
in-game music), previews/ (contact sheets for humans).

Files are copied over the destination (overwritten when they exist); nothing is deleted, because the remake
writes its own derived data next to the copies (e.g. games/age/rooms/make_room_data.py -> data/rooms/scene/).
A file dropped from the export therefore stays until removed by hand.
"""
import os, shutil, sys, time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)                                     # reveng age/
SRC = os.path.join(ROOT, 'export')
DST = os.path.join(os.path.dirname(ROOT), 'remake', 'games', 'age', 'data')

FOLDERS = ['models', 'worlds', 'levels', 'palettes', 'sprites', 'dialogue', 'rooms', 'images', 'fonts',
           'docs_computer', 'sounds', 'text']
SKIP_SUFFIX = ('_script.txt',)


def _ignore(_dir, names):
    return [n for n in names if n.endswith(SKIP_SUFFIX)]


def step_install():
    if not os.path.isdir(SRC):
        sys.exit('install: %s missing; run tools/export_age.py first' % SRC)
    os.makedirs(DST, exist_ok=True)
    total = 0
    for f in FOLDERS:
        s = os.path.join(SRC, f)
        d = os.path.join(DST, f)
        if not os.path.isdir(s):
            print('  install: %s missing in the export, skipped' % f)
            continue
        shutil.copytree(s, d, ignore=_ignore, dirs_exist_ok=True)
        n = sum(len(files) for _r, _d, files in os.walk(s))
        total += n
        print('  install: %-14s %5d files' % (f, n))
    print('  install: %d files into %s' % (total, DST))


if __name__ == '__main__':
    t = time.time()
    step_install()
    print('  [install %.1fs]' % (time.time() - t))
