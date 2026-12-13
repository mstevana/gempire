"""Dump AGE text files (CP437, CRLF) to UTF-8: DOCS.STK *.TX?/*.MN?, INTRO.STK INTRO.ST?, ALL.ASK.
Language letter: A English, B French, C Italian, D Spanish, E German (INTRO.EXE "BEADC" table DS:0828,
indexed by the menu choice 0 FR, 1 DE, 2 GB, 3 SP, 4 IT). '#' in the docs is drawn as a degree sign by EMPIRE8.LET.
usage: python text2utf8.py"""
import os, glob
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'assets', 'text')
LANG = {'A': 'en', 'B': 'fr', 'C': 'it', 'D': 'es', 'E': 'de'}
files = sorted(glob.glob(os.path.join(ROOT, 'extracted', 'DOCS', '*.TX?')) + glob.glob(os.path.join(ROOT, 'extracted', 'DOCS', '*.MN?'))
               + glob.glob(os.path.join(ROOT, 'extracted', 'INTRO', 'INTRO.ST?')))
files.append(os.path.join(os.path.dirname(ROOT), 'original age', 'ALL.ASK'))
files = [f for f in files if not os.path.basename(f).startswith('_')]
for p in files:
    d = open(p, 'rb').read().split(b'\x1a')[0]
    t = d.decode('cp437').replace('\r\n', '\n')
    base = os.path.basename(p)
    sub = LANG.get(base[-1], 'all') if base != 'ALL.ASK' else 'all'
    od = os.path.join(OUT, sub); os.makedirs(od, exist_ok=True)
    open(os.path.join(od, base + '.txt'), 'w', encoding='utf-8').write(t)
    print(sub, base, len(d))
