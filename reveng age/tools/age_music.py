"""AGE music: parse EMPIRE2/AGE .MDY+.TBR (INTRO.STK) with the unchanged GE tool reveng ge/tools/music.py,
export MIDI and (with numba installed) an OPL2 WAV render into reveng age/assets/music/.
usage: python age_music.py [--no-wav]"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(os.path.dirname(ROOT), 'reveng ge', 'tools'))
import music as M
from collections import Counter
EXT = os.path.join(ROOT, 'extracted', 'INTRO'); OUT = os.path.join(ROOT, 'assets', 'music')
os.makedirs(OUT, exist_ok=True)
rep = []
for song, bank in [('EMPIRE2', 'EMPIRE2'), ('AGE', 'AGE')]:
    timbres, ti = M.parse_tbr(os.path.join(EXT, bank + '.TBR'))
    hdr, ev, mi = M.parse_mdy(os.path.join(EXT, song + '.MDY'))
    rep.append('== %s.MDY + %s.TBR' % (song, bank))
    rep.append('TBR %s; timbres %s' % (ti, [t['name'] for t in timbres]))
    rep.append('MDY header %s' % hdr)
    rep.append('MDY parse %s' % mi)
    rep.append('events %s' % dict(Counter(k for _, k, _, _ in ev)))
    voices = sorted({v for _, k, v, _ in ev if k == 'on'})
    rep.append('voices with notes %s' % voices)
    writes, tlog, sec = M.drive_song(hdr, ev, timbres)
    rep.append('tempo log %s; one pass %.2f s; %d OPL writes' % (tlog, sec, len(writes)))
    M.export_midi(os.path.join(OUT, song + '.mid'), hdr, ev, timbres)
    if '--no-wav' not in sys.argv:
        raw, chan = M.render_writes(writes, sec + 2.0)
        y = M.resample(raw, M.OPL_RATE, M.OUT_RATE)
        M.write_wav(os.path.join(OUT, song + '_adlib.wav'), y)
        rep.append('WAV %.2f s' % (len(y) / M.OUT_RATE))
txt = '\n'.join(rep); print(txt)
open(os.path.join(OUT, 'music_report.txt'), 'w', encoding='utf-8').write(txt + '\n')
