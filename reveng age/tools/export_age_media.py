"""AGE export: 2D rooms, images, fonts, docs computer, sounds, music, video, texts.
Called by export_age.py (steps rooms images docs sounds music video text)."""
import glob, json, os, shutil, struct, sys, wave
from export_age import (OUT, EXT, ROOT, ORIG, GAME, LANGS, ext, out, wjson, rjson, clt8, find, read_rxy,
                        png_indexed)

LANG_ORDER = ['A', 'B', 'C', 'D', 'E']


def _age2d():
    import age2d
    return age2d


# ------------------------------------------------------------------------------------------------ 2D rooms
ROOMS = ['M2_01', 'M3_00', 'M5_00', 'M6_00', 'M6_01', 'M6_02', 'M6_03', 'M6_04', 'M9_00']


def render_ani(ani_path, bg_pix, pal, odir, prefix):
    """ANI -> JSON-able layer list + one strip PNG per layer (all frames over the backdrop, cropped)."""
    from PIL import Image
    A = _age2d()
    from ani2png import parse_ani
    a = parse_ani(open(ani_path, 'rb').read())
    pics = {}
    pic_info = []
    for i, n in enumerate(a['pictures']):
        info = {'slot': i, 'name': n}
        if i and n:
            nb = n.split('.')[0]
            sh = A.load_sheet(nb)
            rx = A.rxy_for(nb if sh is None else sh[2])
            rects = [list(r) for r in A.read_rxy(rx)] if rx else []
            pics[i] = (sh, rects)
            if sh:
                info.update({'sheet': sh[2], 'png': 'sheets/%s.png' % sh[2], 'rxy': os.path.basename(rx) if rx else None,
                             'rects_lrtb': rects})
                p = out('rooms', 'sheets', sh[2] + '.png')
                if not os.path.exists(p):
                    png_indexed(sh[0], 320, 200, sh[1], p, True)
        pic_info.append(info)
    layers = []
    for li, L in enumerate(a['layers']):
        frames = []
        for fr in L['frames']:
            frames.append([{'pict': pc['pict'], 'rect': pc['rect'], 'x': L['posX'] + pc['x'], 'y': L['posY'] + pc['y']}
                           for pc in fr])
        lay = {'index': li, 'name': L['name'], 'name2': L.get('name2'), 'posX': L['posX'], 'posY': L['posY'],
               'transparent': L['transparent'], 'frame_count': len(frames), 'frames': frames}
        # strip
        bufs = []
        for fr in L['frames']:
            buf = bytearray(bg_pix)
            for pc in fr:
                if pc['pict'] in pics and pics[pc['pict']][0]:
                    sh, rects = pics[pc['pict']]
                    if pc['rect'] < len(rects):
                        A.blit(buf, sh[0], rects[pc['rect']], L['posX'] + pc['x'], L['posY'] + pc['y'], L['transparent'])
            bufs.append(buf)
        xs, ys = [], []
        for buf in bufs:
            for i in range(64000):
                if buf[i] != bg_pix[i]:
                    xs.append(i % 320); ys.append(i // 320)
        if xs:
            x0, x1, y0, y1 = max(0, min(xs)), min(319, max(xs)), max(0, min(ys)), min(199, max(ys))
            lay['bbox_lrtb'] = [x0, x1, y0, y1]
            w, h = x1 - x0 + 1, y1 - y0 + 1
            strip = Image.new('RGB', (len(bufs) * (w + 1), h), (255, 0, 255))
            for k, buf in enumerate(bufs):
                im = Image.frombytes('P', (320, 200), bytes(buf)); im.putpalette([c for rgb in pal for c in rgb])
                strip.paste(im.convert('RGB').crop((x0, y0, x1 + 1, y1 + 1)), (k * (w + 1), 0))
            fn = '%s_L%02d.png' % (prefix, li)
            strip.save(os.path.join(odir, fn))
            lay['strip_png'] = 'anim/' + fn
        layers.append(lay)
    return {'file': os.path.basename(ani_path), 'pictures': pic_info, 'layers': layers,
            'parsed': a['parsed'], 'size': a['size'],
            'timing': 'frame timing is in EMPIRE.EXE (sequencer 0357:06D4), not in the file'}


def step_rooms():
    import ims2png
    A = _age2d()
    rooms = {}
    for lv in ROOMS:
        p, n = int(lv[1]), int(lv[3:5])
        lvj = rjson(out('levels', lv + '.json'))
        r = {'game': GAME, 'format': 'age-room-1', 'level': lv, 'view_height': lvj['view_height_2d']}
        ims = ext('WORLD', '2S%d_%02d.IMS' % (p, n))
        cltp = ext('WORLD', '2S%d_%02d.CLT' % (p, n))
        pal = clt8(cltp) if os.path.exists(cltp) else None
        r['palette'] = os.path.basename(cltp) if pal else None
        if os.path.exists(ims) and pal:
            pix = ims2png.decode_ims(open(ims, 'rb').read())
            png_indexed(pix, 320, 200, pal, out('rooms', '2S%d_%02d.png' % (p, n)))
            r['backdrop'] = '2S%d_%02d.png' % (p, n)
        else:
            pix = bytes(64000)
            r['backdrop'] = None
            r['note'] = 'no backdrop IMS (only the palette %s); the 3D world of the level is drawn' % r['palette']
        vp = ext('WORLD', '1S%d_%02d.RXY' % (p, n))
        r['viewport_lrtb'] = read_rxy(vp)[0][0] if os.path.exists(vp) else None
        zp = ext('WORLD', 'ZONE_%d%02d.RXY' % (p, n))
        hs = []
        if os.path.exists(zp):
            rects, cnt = read_rxy(zp)
            for i, rc in enumerate(rects[:cnt]):
                key = -(1000 + i)
                hs.append({'index': i, 'key': key, 'rect_lrtb': rc, 'enabled_at_load': rc[1] >= 0,
                           'triggers': [t['index'] for t in lvj['triggers'] if t['key'] == key]})
        r['hotspots'] = hs
        r['hotspot_rule'] = ('click inside rect i -> event action key -(1000+i) with the click action code '
                             '([0x254A], default 99; set by SET_CLICK_ACTION = var+50); HOTSPOT op toggles the sign '
                             'of x2; right button -> action(WORLD, 0x46); objects need params reach_range (0357)')
        ap = ext('WORLD', 'BMP_%d%02d.ANI' % (p, n))
        r['animation'] = render_ani(ap, pix, pal, out('rooms', 'anim', 'x')[:-2], 'BMP_%d%02d' % (p, n)) \
            if os.path.exists(ap) and pal else None
        r['script_triggers'] = len(lvj['triggers'])
        r['world_json'] = lvj['world_json']
        wjson(out('rooms', lv + '.json'), r)
        rooms[lv] = {'backdrop': r['backdrop'], 'hotspots': len(hs),
                     'anim_layers': len(r['animation']['layers']) if r['animation'] else 0}
    wjson(out('rooms', 'rooms.json'), {'game': GAME, 'rooms': rooms,
                                       'special': {'2BIT01': 'M2_09.3DW sequence frame (SQ switch, 0357:000D)'}})
    print('rooms: %s' % rooms)


# ------------------------------------------------------------------------------------------------ images
def step_images():
    A = _age2d()
    import ims2png
    from cmp2png import decode_cmp
    index = {}
    for p in sorted(glob.glob(ext('*', '*.IMS')) + glob.glob(ext('*', '*.CMP'))):
        arch = os.path.basename(os.path.dirname(p)); base = os.path.basename(p)[:-4]
        if p.endswith('.IMS'):
            pix = ims2png.decode_ims(open(p, 'rb').read()); pd = A.ims_palette(base)
        else:
            pix = bytes(decode_cmp(open(p, 'rb').read())); pd = A.cmp_palette(base)
        pal = A.palette(pd)
        png_indexed(pix, 320, 200, pal, out('images', arch, base + '.png'))
        e = {'archive': arch, 'format': p[-3:], 'palette': pd, 'png': '%s/%s.png' % (arch, base)}
        rx = A.rxy_for(base)
        if rx:
            rects, cnt = read_rxy(rx)
            e['rxy'] = os.path.basename(rx); e['rects_lrtb'] = rects; e['rxy_count_field'] = cnt
        index['%s/%s' % (arch, base)] = e
    # RXY files that go with the cockpit / HUD
    extra = {}
    for p in sorted(glob.glob(ext('*', '*.RXY'))):
        rects, cnt = read_rxy(p)
        extra['%s/%s' % (os.path.basename(os.path.dirname(p)), os.path.basename(p))] = {'count_field': cnt, 'rects_lrtb': rects}
    wjson(out('images', 'images.json'), {'game': GAME, 'note': 'IMS = 256-colour LZSS, CMP = GE 4-bit RLE drawn with '
                                         'entries 0..15 of the current CLT; palette per image as chosen in '
                                         'tools/age2d.py (same-name CLT, 2OMPTEUR for DOCS, room CLT, JOUR_<planet>)',
                                         'images': index, 'rxy': extra})
    # font
    from let2png import render as render_let
    let = find('EMPIRE8.LET')
    shutil.copyfile(let, out('fonts', 'EMPIRE8.LET'))
    im, (w, h, f0, f1) = render_let(open(let, 'rb').read())
    im.save(out('fonts', 'EMPIRE8.png'))
    wjson(out('fonts', 'EMPIRE8.json'), {'file': 'EMPIRE8.LET', 'glyph_w': w, 'glyph_h': h, 'first': f0, 'last': f1,
                                         'format': 'u8 w, u8 h, u8 first, u8 last, then h bytes per glyph (GE .LET)',
                                         'special_glyphs': {'0x23 #': 'degree sign', '0xAE/0xAF': 'NPC speech marks',
                                                            '0xC7/0xC8': 'computer face', '0xCB/0xCC': 'computer alert'}})
    print('images: %d sheets, %d RXY; font %dx%d' % (len(index), len(extra), w, h))


# ------------------------------------------------------------------------------------------------ docs computer
def read_text(path):
    return open(path, 'rb').read().split(b'\x1a')[0].decode('cp437').replace('\r\n', '\n')


def parse_menu(t):
    o = []
    for l in t.split('\n'):
        if l.strip() == '@':
            break
        if l.strip():
            o.append(l.rstrip())
    return o


def parse_sections(t):
    sec, cur, lines = {}, None, []
    for l in t.split('\n'):
        s = l.rstrip()
        if s.startswith('[') and s.endswith(']'):
            cur, lines = s[1:-1], []
        elif s == '.' and cur is not None:
            sec[cur] = lines; cur = None
        elif cur is not None:
            lines.append(s)
    return sec


def parse_tableau(t):
    recs, lines = [], t.split('\n')
    i = 0
    while i < len(lines):
        s = lines[i].strip()
        if s.isdigit():
            idx = int(s); i += 1
            title = lines[i].strip() if i < len(lines) else ''; i += 1
            body = []
            while i < len(lines) and lines[i].strip() != '.':
                if lines[i].strip():
                    body.append(lines[i].rstrip())
                i += 1
            recs.append({'help_rect': idx, 'title': title, 'lines': body})
        i += 1
    return recs


def step_docs():
    D = ext('DOCS')
    A = _age2d()
    help_rects = read_rxy(os.path.join(D, 'HELP.RXY'))
    pages = {}
    for L in LANG_ORDER:
        g = lambda n: os.path.join(D, n + L) if os.path.exists(os.path.join(D, n + L)) else None
        pg = {'language': LANGS[L], 'letter': L,
              'menu': parse_menu(read_text(g('MENU.MN'))), 'welcome': read_text(g('MENU.TX')).rstrip().split('\n'),
              'formec_menu': parse_menu(read_text(g('FORMEC.MN'))), 'formec': parse_sections(read_text(g('FORMEC.TX'))),
              'weapons_menu': parse_menu(read_text(g('ARME.MN'))), 'weapons': parse_sections(read_text(g('ARME.TX'))),
              'planets_menu': parse_menu(read_text(g('PLANET.MN'))), 'planets': parse_sections(read_text(g('GALAXY.TX'))),
              'cities_menu': parse_menu(read_text(g('CITY.MN'))),
              'antigrav': read_text(g('ANTIGRAV.TX')).rstrip().split('\n'),
              'dashboard_help': parse_tableau(read_text(g('TABLEAU.TX')))}
        if L == 'B':
            pg['french_only'] = {n: read_text(os.path.join(D, n + '.TXB')).rstrip().split('\n')
                                 for n in ('ECRAN', 'MAINTIEN', 'MOTEUR', 'REPAR')}
        pages[L] = pg
        wjson(out('docs_computer', 'pages_%s.json' % L), pg)
    # screens: the DEC composites and the ANI layers of the docs (2OMPTEUR palette)
    from ani2png import parse_dec
    scenes = {}
    for p in sorted(glob.glob(os.path.join(D, '*.DEC'))):
        base = os.path.basename(p)[:-4]
        d = parse_dec(open(p, 'rb').read())
        scenes[base + '.DEC'] = {'pictures': d['pictures'], 'layers': d['layers'], 'parsed': d['parsed'], 'size': d['size']}
    for p in sorted(glob.glob(os.path.join(D, '*.ANI'))):
        base = os.path.basename(p)[:-4]
        bgname = None
        from ani2png import parse_ani
        a = parse_ani(open(p, 'rb').read())
        sh = A.load_sheet(a['pictures'][0].split('.')[0]) if a['pictures'][0] else None
        bg = bytearray(sh[0]) if sh else bytearray(64000)
        pal = sh[1] if sh else A.palette('2OMPTEUR.CLT')
        scenes[base + '.ANI'] = render_ani(p, bg, pal, out('docs_computer', 'anim', 'x')[:-2], base)
    wjson(out('docs_computer', 'screens.json'), {'game': GAME, 'help_rects_lrtb': help_rects[0],
                                                 'help_rects_note': 'HELP.RXY: 34 hotspots on the 2OMPTEUR dashboard; '
                                                                    'dashboard_help[i].help_rect indexes them',
                                                 'background': 'images/DOCS/2CRANDOC.png (ECRANDOC.CMP -> 2CRANDOC.IMS)',
                                                 'scenes': scenes})
    print('docs computer: 5 languages, %d scenes' % len(scenes))


# ------------------------------------------------------------------------------------------------ sounds
def step_sounds():
    from snd2wav import read_snd
    idx = {}
    for p in sorted(glob.glob(ext('*', '*.SND'))):
        d = open(p, 'rb').read()
        flags, rate, pcm = read_snd(d)
        n = (d[1] << 16) | (d[2] << 8) | d[3]
        arch = os.path.basename(os.path.dirname(p)); name = os.path.basename(p)[:-4]
        rel = ('%s.wav' % name) if arch == 'WORLD' else ('intro/%s.wav' % name)
        w = wave.open(out('sounds', rel), 'wb'); w.setnchannels(1); w.setsampwidth(1); w.setframerate(rate)
        w.writeframes(bytes((b + 128) & 255 for b in pcm)); w.close()
        idx[rel] = {'source': '%s/%s.SND' % (arch, name), 'flags': flags, 'volume_shift': flags & 0x7F, 'rate': rate,
                    'samples': n, 'seconds': round(n / rate, 3), 'size': len(d), 'exact': 6 + n == len(d)}
    wjson(out('sounds', 'sounds.json'), {'game': GAME, 'note': 'WORLD sounds (in-game) at the top level as GE '
                                         'data/sounds/NAME.wav; INTRO sounds in intro/. Level sound tables name them '
                                         '"<priority digit><NAME>.SND" (ALL.DAT + level DAT)', 'sounds': idx})
    print('sounds: %d WAV' % len(idx))


# ------------------------------------------------------------------------------------------------ music
def step_music():
    import music as M
    E = ext('INTRO')
    rep = {}
    for song, bank in [('EMPIRE2', 'EMPIRE2'), ('AGE', 'AGE')]:
        timbres, ti = M.parse_tbr(os.path.join(E, bank + '.TBR'))
        hdr, ev, mi = M.parse_mdy(os.path.join(E, song + '.MDY'))
        writes, tlog, sec = M.drive_song(hdr, ev, timbres)
        M.export_midi(out('music', song + '.mid'), hdr, ev, timbres)
        raw, chan = M.render_writes(writes, sec + 2.0)
        y = M.resample(raw, M.OPL_RATE, M.OUT_RATE)
        M.write_wav(out('music', song + '.wav'), y)
        shutil.copyfile(os.path.join(E, song + '.MDY'), out('music', song + '.MDY'))
        shutil.copyfile(os.path.join(E, bank + '.TBR'), out('music', bank + '.TBR'))
        rep[song] = {'mdy': song + '.MDY', 'tbr': bank + '.TBR', 'timbres': [t['name'] for t in timbres],
                     'parse': str(mi), 'tempo_log': str(tlog), 'seconds_one_pass': round(sec, 2),
                     'wav': song + '.wav', 'midi': song + '.mid',
                     'played': {'EMPIRE2': 'during the Tomahawk logo video (INTRO 0578:0731), AdLib only',
                                'AGE': 'during the title (INTRO 05FF:21AB), AdLib only; else AGE1-3.SND'}[song]}
    rep['_note'] = 'EMPIRE.EXE has no MDY player: AGE has no in-game music (GE loops EMPIRE.MDY in game)'
    wjson(out('music', 'music.json'), rep)
    print('music: %s' % {k: v['seconds_one_pass'] for k, v in rep.items() if not k.startswith('_')})


# ------------------------------------------------------------------------------------------------ video
def step_video():
    import imd2png, ims2png
    from PIL import Image
    idx = {}
    for f in sorted(glob.glob(os.path.join(ORIG, '*.IMD'))):
        name = os.path.basename(f)[:-4]
        d = open(f, 'rb').read()
        count, recs, end = imd2png.frames(d)
        pal = clt8(ext('INTRO', name + '.CLT'))
        flat = [c for rgb in pal for c in rgb]
        buf = bytearray(64000)
        for i, (off, sz) in enumerate(recs):
            imd2png.decode(buf, d, off + (0x301 if i == 0 else 0))
            im = Image.frombytes('P', (320, 200), bytes(buf)); im.putpalette(flat)
            im.save(out('video', name, '%03d.png' % i))
        idx[name] = {'file': name + '.IMD', 'size': len(d), 'header_count': count, 'frames': len(recs),
                     'end_offset': end, 'palette': name + '.CLT', 'frame_period_ms': 33,
                     'pngs': '%s/000.png .. %03d.png' % (name, len(recs) - 1)}
    wjson(out('video', 'video.json'), {'game': GAME, 'order': ['DIO', 'DISK', 'CLA', 'PUCE', 'TOM'],
                                       'note': 'Tomahawk logo sequence (INTRO 0578:066D); frame 0 raw, then deltas; '
                                               'at most 30 fps; the player shows the last frame twice',
                                       'videos': idx})
    print('video: %s' % {k: v['frames'] for k, v in idx.items()})


# ------------------------------------------------------------------------------------------------ texts
def step_text():
    o = {}
    for L in LANG_ORDER:
        p = ext('INTRO', 'INTRO.ST' + L)
        o[L] = parse_menu(read_text(p))
    wjson(out('text', 'intro_menu.json'), {'note': 'INTRO.ST<L>: the 3 lines of the cockpit menu (guided tour, '
                                                   'start of game, "your turn")', 'lines': o})
    shutil.copyfile(os.path.join(ORIG, 'ALL.ASK'), out('text', 'ALL.ASK'))
    open(out('text', 'ALL.ASK.txt'), 'w', encoding='utf-8').write(read_text(os.path.join(ORIG, 'ALL.ASK')))
    # per-language level and global strings, one file per language (convenience for i18n)
    allj = rjson(out('levels', 'ALL.json'))
    for L in LANG_ORDER:
        d = {'ALL': allj['messages'][L]}
        for p in sorted(glob.glob(out('levels', 'M?_??.json'))):
            r = rjson(p)
            d[r['level']] = r['messages'][L]
        wjson(out('text', 'strings_%s.json' % LANGS[L]), d)
    print('text: intro menu, ALL.ASK, strings per language')
