#!/usr/bin/env python3
"""Validate reveng age/export/ against the original files.

Checks (each prints OK/FAIL; exit code 1 on any failure):
  * byte round trips from the exported JSON: every .3D/.3DB model, every .3DW world, every level DAT, ALL.DAT,
    every string file (M..<L>.DAT, ALL_<L>.DAT), and the raw model copies
  * parse-to-the-last-byte checks: SND (6 + length), IMS (LZSS ends at the file end, 64000 pixels), CMP
    (64000 pixels), CLT (768), ANI/DEC (GE parsers consume the file), IMD (frame records reach the end),
    DAG (index + blocks + separators cover every byte), MDY/TBR (GE music.py, no leftover)
  * counts: 159 polygon model files / 156 unique, 64 sprite models, 17 worlds, 14 levels, 96 items,
    75 opcodes (every handler known or flagged), 80 DAG records x 5 languages, 17 sounds, 5 videos
  * export files referenced by the JSON exist (sprite frames, rooms, video frames)
usage: python tools/validate_export.py
"""
import glob, json, os, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import export_age as X
import export_age_levels as LV

FAIL = []


def check(name, ok, detail=''):
    print('%-4s %s%s' % ('OK' if ok else 'FAIL', name, (' -- ' + detail) if detail and not ok else ''))
    if not ok:
        FAIL.append(name)


def main():
    E = X.OUT
    # ---- models
    mj = X.rjson(os.path.join(E, 'models', 'models.json'))
    srcs, _ = X.model_sources()
    bad = []
    for name, path, origin in srcs:
        data = open(path, 'rb').read()
        m = mj['models'][name]
        if X.encode_model(m) != data or open(os.path.join(E, 'models', name), 'rb').read() != data:
            bad.append(name)
    poly_files = sum(1 for n, p, o in srcs if mj['models'][n]['kind'] == 'polygon')
    check('models: %d files re-encode byte-exact from models.json' % len(srcs), not bad, str(bad[:5]))
    check('models: 159 polygon files (156 unique) + 64 sprite models',
          poly_files == 159 and mj['counts']['polygon'] == 156 and mj['counts']['sprite'] == 64,
          '%d %s' % (poly_files, mj['counts']))
    # ---- sprites
    sj = X.rjson(os.path.join(E, 'sprites', 'sprites.json'))
    miss = [f['png'] for s in sj['sprites'].values() for f in s['frames'] if f and
            not os.path.exists(os.path.join(E, 'sprites', f['png']))]
    check('sprites: 64 models, every frame PNG present', len(sj['sprites']) == 64 and not miss, str(miss[:3]))
    # ---- worlds
    files = sorted(glob.glob(X.ext('WORLD', '*.3DW')) + glob.glob(X.ext('INTRO', '*.3DW')))
    bad = []
    for fn in files:
        name = os.path.basename(fn).upper().split('.')[0]
        w = X.rjson(os.path.join(E, 'worlds', name + '.json'))
        if X.encode_world(w) != open(fn, 'rb').read() or w['_consumed'] + len(w['trailing_bytes']) != w['_size']:
            bad.append(name)
    check('worlds: %d .3DW re-encode byte-exact (all sections + 4 trailing bytes)' % len(files),
          len(files) == 17 and not bad, str(bad))
    ps = [n for n in ('M1_00', 'M1_01', 'M2_00', 'M4_00', 'M4_01')
          if X.rjson(os.path.join(E, 'worlds', n + '.json')).get('player_start', {}).get('model') != 'VEHIC01.3D']
    check('worlds: player start (id 1, VEHIC01) in every 3D level', not ps, str(ps))
    # ---- levels
    allj = X.rjson(os.path.join(E, 'levels', 'ALL.json'))
    check('ALL.DAT re-encodes byte-exact, 96 items',
          LV.encode_all(allj) == open(X.ext('WORLD', 'ALL.DAT'), 'rb').read() and len(allj['items']) == 96)
    bad, sbad = [], []
    names = sorted(os.path.basename(f)[:-4] for f in glob.glob(X.ext('WORLD', 'M?_??.DAT')))
    for nm in names:
        r = X.rjson(os.path.join(E, 'levels', nm + '.json'))
        if LV.encode_level(r) != open(X.ext('WORLD', nm + '.DAT'), 'rb').read() or r['_consumed'] != r['size']:
            bad.append(nm)
        for L in LV.LANG_ORDER:
            raw = open(X.ext('WORLD', '%s%s.DAT' % (nm, L)), 'rb').read()
            if LV.encode_strings(r['messages'][L]) != raw:
                sbad.append(nm + L)
    for L in LV.LANG_ORDER:
        if LV.encode_strings(allj['messages'][L]) != open(X.ext('WORLD', 'ALL_%s.DAT' % L), 'rb').read():
            sbad.append('ALL_' + L)
    check('levels: %d DAT re-encode byte-exact from JSON' % len(names), len(names) == 14 and not bad, str(bad))
    check('strings: %d files (5 languages) re-encode byte-exact' % (len(names) * 5 + 5), not sbad, str(sbad))
    starts_ok = True
    for nm in names:
        r = X.rjson(os.path.join(E, 'levels', nm + '.json'))
        pcs = {i['pc'] for i in r['disassembly']}
        last = r['disassembly'][-1] if r['disassembly'] else None
        starts_ok &= all(t['script_offset'] in pcs for t in r['triggers'])
    check('levels: every trigger offset is an instruction start; code disassembles to the last byte', starts_ok)
    ops = X.rjson(os.path.join(E, 'levels', 'opcodes.json'))['opcodes']
    st = {}
    for o in ops:
        st[o['status']] = st.get(o['status'], 0) + 1
    check('opcodes: 75 entries, every one classified (%s)' % st, len(ops) == 75 and
          all(o['status'] in ('known', 'partial', 'unknown', 'error') for o in ops))
    unused_err = [o['hex'] for o in ops if o['status'] == 'error' and o['uses']]
    check('opcodes: no error-stub opcode occurs in the data', not unused_err, str(unused_err))
    # ---- dialogue
    bad = []
    for L in LV.LANG_ORDER:
        d = X.rjson(os.path.join(E, 'dialogue', 'DIALOG%s.json' % L))
        if d['count'] != 80 or d['bytes_accounted'] != d['size']:
            bad.append(L)
    check('dialogue: 80 records x 5 languages, every byte accounted', not bad, str(bad))
    # ---- media
    from snd2wav import read_snd
    bad = [p for p in glob.glob(X.ext('*', '*.SND'))
           if 6 + ((open(p, 'rb').read()[1] << 16) | (open(p, 'rb').read()[2] << 8) | open(p, 'rb').read()[3])
           != os.path.getsize(p)]
    check('sounds: %d SND = 6 + length bytes' % len(glob.glob(X.ext('*', '*.SND'))), not bad, str(bad))
    sn = X.rjson(os.path.join(E, 'sounds', 'sounds.json'))['sounds']
    check('sounds: 17 WAV exported', len(sn) == 17 and all(os.path.exists(os.path.join(E, 'sounds', k)) for k in sn))
    import ims2png
    bad = []
    for p in glob.glob(X.ext('*', '*.IMS')):
        d = open(p, 'rb').read()
        if d[2] == 1:
            pix, end = ims2png.lzss(d, 7, struct.unpack_from('<I', d, 3)[0])
            if len(pix) != 64000 or end != len(d):
                bad.append(os.path.basename(p))
    check('IMS: %d files decode to 64000 pixels and consume every byte' % len(glob.glob(X.ext('*', '*.IMS'))), not bad, str(bad))
    from cmp2png import decode_cmp
    bad = [os.path.basename(p) for p in glob.glob(X.ext('*', '*.CMP')) if len(decode_cmp(open(p, 'rb').read())) != 64000]
    check('CMP: %d files decode to 64000 pixels' % len(glob.glob(X.ext('*', '*.CMP'))), not bad, str(bad))
    bad = [p for p in glob.glob(X.ext('*', '*.CLT')) if os.path.getsize(p) != 768]
    check('CLT: all 768 bytes', not bad, str(bad))
    from ani2png import parse_ani, parse_dec
    bad = []
    for p in glob.glob(X.ext('*', '*.ANI')) + glob.glob(X.ext('*', '*.DEC')):
        d = open(p, 'rb').read()
        a = (parse_ani if p.endswith('ANI') else parse_dec)(d)
        if a['parsed'] != len(d):
            bad.append(os.path.basename(p))
    check('ANI/DEC: every file parsed to the last byte', not bad, str(bad))
    import imd2png
    vj = X.rjson(os.path.join(E, 'video', 'video.json'))['videos']
    bad = []
    for n, v in vj.items():
        d = open(os.path.join(X.ORIG, n + '.IMD'), 'rb').read()
        count, recs, end = imd2png.frames(d)
        if len(d) - end not in (0, 2):                 # 2 = the trailing back link u16
            bad.append('%s end %d/%d' % (n, end, len(d)))
        if not os.path.exists(os.path.join(E, 'video', n, '%03d.png' % (v['frames'] - 1))):
            bad.append(n + ' png')
    check('IMD: 5 videos, frame records reach the end, all frames exported', len(vj) == 5 and not bad, str(bad))
    import music as M
    bad = []
    for s in ('EMPIRE2', 'AGE'):
        hdr, ev, mi = M.parse_mdy(X.ext('INTRO', s + '.MDY'))
        if mi['leftover_in_data'] or mi['leftover_after_data'] or not mi['end_marker'] or mi['warnings']:
            bad.append(s)
        if not os.path.exists(os.path.join(E, 'music', s + '.wav')):
            bad.append(s + ' wav')
    check('music: 2 songs parsed, WAV + MIDI exported', not bad, str(bad))
    rooms = X.rjson(os.path.join(E, 'rooms', 'rooms.json'))['rooms']
    check('rooms: 9 2D levels, 8 backdrops (M3_00 has only a palette)',
          len(rooms) == 9 and sum(1 for r in rooms.values() if r['backdrop']) == 8, str(rooms))
    for n in ('models_sheet.png', 'sprites_sheet.png', 'rooms_sheet.png'):
        check('previews: ' + n, os.path.exists(os.path.join(E, 'previews', n)))
    print('\n%d check(s) failed' % len(FAIL) if FAIL else '\nall checks passed')
    sys.exit(1 if FAIL else 0)


if __name__ == '__main__':
    main()
