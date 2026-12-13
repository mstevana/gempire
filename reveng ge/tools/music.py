#!/usr/bin/env python3
"""
music.py - Galactic Empire (Coktel Vision, 1990) music / sound-effect converter.

Formats (see docs/format_music.md for the evidence):
  EMPIRE.TBR  Coktel timbre bank (ScummVM gob "SND"): 9 named 2-operator OPL instruments.
  EMPIRE.MDY  Coktel AdLib song (ScummVM gob "MUS"/MDY, played by MUSPlayer), MIDI-like stream.
  EMPIRE.MUS  NOT music: PC-speaker sound-effect bank (frequency sweeps) used when no AdLib
              sample path is available; player at EMPIRE.EXE 395C:004D / ISR 395C:00C6.

What it does:
  * parses TBR + MDY exactly (reports unconsumed bytes),
  * replays the song through a port of the game's AdLib driver (ScummVM gob AdLib/MUSPlayer,
    cross-checked against EMPIRE.EXE 25AF:02D2 / 24C8:xxxx) producing timed OPL2 register writes,
  * renders the register stream with a YM3812 (OPL2) emulator (Nuked-OPL3-style operator,
    envelope, LFO and rhythm logic, OPL2 subset) at the chip rate 49716 Hz, resampled to 44.1 kHz,
  * exports a General-MIDI approximation of the song,
  * decodes EMPIRE.MUS and renders every speaker effect (1 kHz tick sweep engine, band-limited
    square wave).

Usage:
    python tools/music.py            # everything -> <project>/music/
    python tools/music.py --no-wav   # parse + MIDI only
numba is used to JIT the OPL emulator if installed (pip install numba); without it the pure-Python
fallback works but takes a long time (tens of minutes for the 4-minute song).
"""
import math, os, struct, sys, wave

import numpy as np

try:
    from numba import njit
except Exception:  # pragma: no cover
    def njit(*a, **k):
        if a and callable(a[0]):
            return a[0]
        return lambda f: f

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))   # .../re
PROJ = os.path.dirname(ROOT)
TBR_PATH = os.path.join(ROOT, 'extracted', 'MORE', 'EMPIRE.TBR')
MDY_PATH = os.path.join(ROOT, 'extracted', 'MORE', 'EMPIRE.MDY')
MUS_PATH = os.path.join(ROOT, 'extracted', 'EMPIRE', 'EMPIRE.MUS')
OUT = os.path.join(PROJ, 'music')

OPL_RATE = 49716          # YM3812 sample rate with a 14.31818 MHz / 4 = 3.579545 MHz clock / 72
OUT_RATE = 44100
PIT_HZ = 1193182

# ================================================================================================
# TBR (timbre bank)
# ================================================================================================
PARAM_NAMES = ['ksl', 'mult', 'fb', 'ar', 'sl', 'eg', 'dr', 'rr', 'tl', 'am', 'vib', 'ksr', 'fm']


def parse_tbr(path):
    d = open(path, 'rb').read()
    vmaj, vmin, count, pos = d[0], d[1], *struct.unpack_from('<HH', d, 2)
    names = []
    for i in range(count):
        raw = d[6 + 9 * i: 15 + 9 * i]
        names.append(raw.split(b'\0')[0].decode('latin-1'))
    timbres = []
    for i in range(count):
        p = list(struct.unpack_from('<28H', d, pos + 56 * i))
        timbres.append({'name': names[i], 'params': p,
                        'op0': dict(zip(PARAM_NAMES, p[0:13])),
                        'op1': dict(zip(PARAM_NAMES, p[13:26])),
                        'wave0': p[26], 'wave1': p[27]})
    end = pos + 56 * count
    info = {'version': (vmaj, vmin), 'count': count, 'timbre_pos': pos, 'size': len(d),
            'consumed': end, 'leftover': len(d) - end,
            'gap_between_names_and_params': pos - (6 + 9 * count)}
    return timbres, info


# ================================================================================================
# MDY (song)
# ================================================================================================
def parse_mdy(path):
    """Returns (header, events, info). events: list of (tick, kind, voice, args) in stream order.
    kind in: 'on' (note, vol), 'off' (note, vel), 'vol' (v,), 'prog' (i,), 'bend' (v14,),
             'ctl' (a, b), 'chpress' (a,), 'tempo' (num, den), 'sysex' (bytes,), 'end' ().
    Parsing follows EMPIRE.EXE 25AF:02D2 (== ScummVM MUSPlayer::pollMusic)."""
    d = open(path, 'rb').read()
    h = {}
    h['version'] = (d[0], d[1])
    h['song_id'] = struct.unpack_from('<I', d, 2)[0]
    h['name'] = d[6:36].split(b'\0')[0].decode('latin-1')
    h['ticks_per_beat'] = d[36]
    h['beats_per_measure'] = d[37]
    h['length_ticks'] = struct.unpack_from('<I', d, 38)[0]
    h['data_size'] = struct.unpack_from('<I', d, 42)[0]
    h['num_commands'] = struct.unpack_from('<I', d, 46)[0]
    h['unused1'] = d[50:58].hex()
    h['sound_mode'] = d[58]          # 1 = OPL percussion (rhythm) mode
    h['pitch_bend_range'] = d[59]    # half tones
    h['base_tempo'] = struct.unpack_from('<H', d, 60)[0]
    h['unused2'] = d[62:70].hex()
    data = d[70:70 + h['data_size']]
    ev = []
    p = 0
    tick = 0
    first = data[p]; p += 1
    tick += first if first else 1       # EXE 25AF:02B9: a first delay of 0 is treated as 1
    last = 0
    ncmd = 0
    warnings = []
    ended = False
    while p < len(data):
        c = data[p]
        if c == 0xF8:
            p += 1
            delay = 0xF8
        elif c == 0xFC:
            ev.append((tick, 'end', -1, ()))
            p += 1
            ended = True
            break
        elif c == 0xF0:
            p += 1
            t1, t2 = data[p], data[p + 1]; p += 2
            if t1 == 0x7F and t2 == 0:
                num, den = data[p], data[p + 1]; p += 2
                ev.append((tick, 'tempo', -1, (num, den)))
                p += 1          # skipped byte (always F7)
            else:
                s = p - 2
                while data[p] != 0xF7:
                    p += 1
                p += 1
                ev.append((tick, 'sysex', -1, (bytes(data[s:p]),)))
            ncmd += 1
            delay = data[p]; p += 1
        else:
            if c >= 0x80:
                p += 1
                last = c
            else:
                c = last
            v = c & 0x0F
            t = c & 0xF0
            if t == 0x80:
                ev.append((tick, 'off', v, (data[p], data[p + 1]))); p += 2
            elif t == 0x90:
                n, vol = data[p], data[p + 1]; p += 2
                ev.append((tick, 'on' if vol else 'off', v, (n, vol)))
            elif t == 0xA0:
                ev.append((tick, 'vol', v, (data[p],))); p += 1
            elif t == 0xB0:
                ev.append((tick, 'ctl', v, (data[p], data[p + 1]))); p += 2
            elif t == 0xC0:
                ev.append((tick, 'prog', v, (data[p],))); p += 1
            elif t == 0xD0:
                ev.append((tick, 'chpress', v, (data[p],))); p += 1
            elif t == 0xE0:
                ev.append((tick, 'bend', v, (data[p] | (data[p + 1] << 7),))); p += 2
            else:
                warnings.append('unknown command %02X at %d' % (c, p))
                while data[p] < 0x80:
                    p += 1
                if data[p] != 0xF8:
                    p -= 1
            ncmd += 1
            delay = data[p]; p += 1
        if delay == 0xF8:
            delay = 240
            if p < len(data) and data[p] != 0xF8:
                delay += data[p]; p += 1
        tick += delay
    info = {'file_size': len(d), 'header_size': 70, 'data_size': h['data_size'],
            'consumed_data': p, 'leftover_in_data': len(data) - p,
            'leftover_after_data': len(d) - 70 - h['data_size'],
            'end_marker': ended, 'commands': ncmd, 'end_tick': tick, 'warnings': warnings}
    return h, ev, info


# ================================================================================================
# AdLib driver (port of ScummVM engines/gob/sound/adlib.cpp, itself a rewrite of Coktel's driver;
# EMPIRE.EXE segment 24C8 has the same entry points: 0B08 setPercussionMode, 0BA9 setPitchRange,
# 0BF1 setVoiceTimbre, 0CAD setVoiceVolume, 0D05 bendVoicePitch, 0D49 noteOn, 0DC0 noteOff)
# ================================================================================================
OPER_TYPE = [0, 0, 0, 1, 1, 1] * 3
OPER_OFFSET = [0, 1, 2, 3, 4, 5, 8, 9, 10, 11, 12, 13, 16, 17, 18, 19, 20, 21]
OPER_VOICE = [0, 1, 2, 0, 1, 2, 3, 4, 5, 3, 4, 5, 6, 7, 8, 6, 7, 8]
VOICE_MEL_OP = [[0, 1, 2, 6, 7, 8, 12, 13, 14], [3, 4, 5, 9, 10, 11, 15, 16, 17]]
VOICE_PERC_OP = [[12, 16, 14, 17, 13], [15, 0, 0, 0, 0]]
PERC_MASKS = [0x10, 0x08, 0x04, 0x02, 0x01]
PIANO = [[1, 1, 3, 15, 5, 0, 1, 3, 15, 0, 0, 0, 1, 0], [0, 1, 1, 15, 7, 0, 2, 4, 0, 0, 0, 1, 0, 0]]
BDRUM = [[0, 0, 0, 10, 4, 0, 8, 12, 11, 0, 0, 0, 1, 0], [0, 0, 0, 13, 4, 0, 6, 15, 0, 0, 0, 0, 1, 0]]
SNARE = [0, 12, 0, 15, 11, 0, 8, 5, 0, 0, 0, 0, 0, 0]
TOM = [0, 4, 0, 15, 11, 0, 7, 5, 0, 0, 0, 0, 0, 0]
CYMBAL = [0, 1, 0, 15, 11, 0, 5, 5, 0, 0, 0, 0, 0, 0]
HIHAT = [0, 1, 0, 15, 11, 0, 7, 5, 0, 0, 0, 0, 0, 0]
PITCH_TOM, PITCH_TOM_TO_SNARE = 24, 7
K_KSL, K_MULT, K_FB, K_AR, K_SL, K_EG, K_DR, K_RR, K_TL, K_AM, K_VIB, K_KSR, K_FM, K_WAVE = range(14)


def cdiv(a, b):
    q = abs(a) // abs(b)
    return q if (a >= 0) == (b >= 0) else -q


class AdLibDriver:
    def __init__(self):
        self.writes = []            # (time_in_ticks_float, reg, val)
        self.now = 0.0
        self.freqs = [self._set_freqs(i * 4, 100) for i in range(25)]
        self.perc = False
        self.perc_bits = 0
        self.trem = self.vibd = self.keysplit = False
        self.wavesel = True
        self.voice_note = [0] * 11
        self.voice_on = [0] * 11
        self.oper_vol = [127] * 18
        self.oper_params = [[0] * 14 for _ in range(18)]
        self.freq_ptr = [0] * 11
        self.half_off = [0] * 11
        self.pitch_range = 1
        self.pitch_step = 25
        self.init_opl()

    # -- helpers --
    def w(self, reg, val):
        self.writes.append((self.now, reg & 0xFF, val & 0xFF))

    @staticmethod
    def _calc_freq(num, den):
        f = ((den * 100) + 6 * num) * 52088
        f //= den * 2500
        return (f * 147456) // 111875

    def _set_freqs(self, num, den):
        val = self._calc_freq(num, den)
        out = [(4 + val) >> 3]
        for _ in range(1, 12):
            val = (val * 106) // 100
            out.append((4 + val) >> 3)
        return out

    # -- init --
    def init_opl(self):
        self.trem = self.vibd = self.keysplit = False
        self.wavesel = True
        self.voice_note = [0] * 11
        self.voice_on = [0] * 11
        self.oper_vol = [127] * 18
        self.freq_ptr = [0] * 11
        self.half_off = [0] * 11
        self.set_percussion_mode(False)
        self.write_bd()
        self.w(0x08, 0)
        for i in range(9):
            self.voice_off(i)
        self.set_pitch_range(1)
        self.enable_wave_select(True)

    def reset(self):
        self.all_off()
        self.init_opl()

    def all_off(self):
        for i in range(11 if self.perc else 9):
            self.note_off(i)

    def set_percussion_mode(self, on):
        if on:
            self.voice_off(6); self.voice_off(7); self.voice_off(8)
            self.set_freq(8, PITCH_TOM, False)
            self.set_freq(7, PITCH_TOM + PITCH_TOM_TO_SNARE, False)
        self.perc = on
        self.perc_bits = 0
        self.init_operator_params()
        self.write_bd()

    def enable_wave_select(self, en):
        self.wavesel = en
        for i in range(18):
            self.w(0xE0 + OPER_OFFSET[i], 0)
        self.w(0x01, 0x20 if en else 0)

    def set_pitch_range(self, r):
        self.pitch_range = max(0, min(12, r))
        self.pitch_step = self.pitch_range * 25

    # -- per-operator register writes --
    def write_bd(self):
        v = (0x80 if self.trem else 0) | (0x40 if self.vibd else 0) | (0x20 if self.perc else 0) | self.perc_bits
        self.w(0xBD, v)

    def write_ksl_vol(self, op):
        p = self.oper_params[op]
        vol = (63 - (p[K_TL] & 0x3F)) * self.oper_vol[op]
        vol = 63 - ((2 * vol + 127) // (2 * 127))
        self.w(0x40 + OPER_OFFSET[op], vol | ((p[K_KSL] << 6) & 0xFF))

    def write_fb_fm(self, op):
        if OPER_TYPE[op] == 1:
            return
        p = self.oper_params[op]
        self.w(0xC0 + OPER_VOICE[op], ((p[K_FB] << 1) | (0 if p[K_FM] else 1)) & 0xFF)

    def write_all(self, op):
        p = self.oper_params[op]
        o = OPER_OFFSET[op]
        self.write_bd()
        self.w(0x08, 0x40 if self.keysplit else 0)
        self.write_ksl_vol(op)
        self.write_fb_fm(op)
        self.w(0x60 + o, ((p[K_AR] << 4) | (p[K_DR] & 0xF)) & 0xFF)
        self.w(0x80 + o, ((p[K_SL] << 4) | (p[K_RR] & 0xF)) & 0xFF)
        self.w(0x20 + o, (0x80 if p[K_AM] else 0) | (0x40 if p[K_VIB] else 0) | (0x20 if p[K_EG] else 0) |
               (0x10 if p[K_KSR] else 0) | (p[K_MULT] & 0xF))
        self.w(0xE0 + o, (p[K_WAVE] & 3) if self.wavesel else 0)

    def set_operator_params(self, op, params, wave):
        for i in range(13):
            self.oper_params[op][i] = params[i] & 0xFF
        self.oper_params[op][13] = wave & 3
        self.write_all(op)

    def init_operator_params(self):
        for i in range(18):
            pp = PIANO[OPER_TYPE[i]]
            self.set_operator_params(i, pp, pp[13])
        if self.perc:
            self.set_operator_params(12, BDRUM[0], BDRUM[0][13])
            self.set_operator_params(15, BDRUM[1], BDRUM[1][13])
            self.set_operator_params(16, SNARE, SNARE[13])
            self.set_operator_params(14, TOM, TOM[13])
            self.set_operator_params(17, CYMBAL, CYMBAL[13])
            self.set_operator_params(13, HIHAT, HIHAT[13])

    def voice_off(self, v):
        self.w(0xA0 + v, 0)
        self.w(0xB0 + v, 0)

    # -- voice API --
    def set_voice_timbre(self, voice, params):
        p0, p1, waves = params[0:13], params[13:26], params[26:28]
        if not self.perc or voice < 6:
            if voice < 9:
                self.set_operator_params(VOICE_MEL_OP[0][voice], p0, waves[0])
                self.set_operator_params(VOICE_MEL_OP[1][voice], p1, waves[1])
        elif voice == 6:
            self.set_operator_params(VOICE_PERC_OP[0][0], p0, waves[0])
            self.set_operator_params(VOICE_PERC_OP[1][0], p1, waves[1])
        else:
            self.set_operator_params(VOICE_PERC_OP[0][voice - 6], p0, waves[0])

    def set_voice_volume(self, voice, vol):
        if not self.perc or voice < 6:
            op = VOICE_MEL_OP[1][voice]
        else:
            op = VOICE_PERC_OP[1 if voice == 6 else 0][voice - 6]
        self.oper_vol[op] = min(vol, 127)
        self.write_ksl_vol(op)

    def bend_voice_pitch(self, voice, bend):
        if self.perc and voice > 6:
            return
        self.change_pitch(voice, min(bend, 0x3FFF))
        self.set_freq(voice, self.voice_note[voice], self.voice_on[voice])

    def note_on(self, voice, note):
        note = max(0, note - 12)
        if self.perc and voice >= 6:
            if voice == 6:
                self.set_freq(6, note, False)
            elif voice == 8:
                self.set_freq(8, note, False)
                self.set_freq(7, note + PITCH_TOM_TO_SNARE, False)
            self.perc_bits |= PERC_MASKS[voice - 6]
            self.write_bd()
        else:
            self.set_freq(voice, note, True)

    def note_off(self, voice):
        if self.perc and voice >= 6:
            self.perc_bits &= ~PERC_MASKS[voice - 6]
            self.write_bd()
        else:
            self.set_freq(voice, self.voice_note[voice], False)

    def change_pitch(self, voice, bend):
        amount = cdiv((bend - 0x2000) * self.pitch_step, 0x2000)
        if amount >= 0:
            full, frac = amount // 25, amount % 25
        else:
            amount = 25 - 1 - amount
            full = -(amount // 25)
            frac = (amount - 25 + 1) % 25
            if frac:
                frac = 25 - frac
        self.half_off[voice] = full
        self.freq_ptr[voice] = frac

    def set_freq(self, voice, note, on):
        self.voice_on[voice] = on
        self.voice_note[voice] = note
        note = max(0, min(95, note + self.half_off[voice]))
        f = self.freqs[self.freq_ptr[voice]][note % 12]
        self.w(0xA0 + voice, f & 0xFF)
        self.w(0xB0 + voice, (0x20 if on else 0) | ((note // 12) << 2) | ((f >> 8) & 3))


def pit_tick_rate(tempo, tpb):
    """EXE 25AF:000F: divisor = 0x1234DC / max(19, tpb*tempo_byte/60). Returns ticks per second."""
    t = (tpb * (tempo & 0xFF)) // 60
    if t == 0:
        div = 65536
    else:
        div = 0x1234DC // max(19, t)
    return PIT_HZ / div


def drive_song(hdr, events, timbres):
    """Replays the event list through the driver. Returns (writes[(seconds, reg, val)], tempo_log)."""
    drv = AdLibDriver()
    drv.reset()
    # rewind()
    base = hdr['base_tempo']
    tempo = base
    drv.set_percussion_mode(hdr['sound_mode'] != 0)
    drv.set_pitch_range(hdr['pitch_bend_range'])
    tpb = hdr['ticks_per_beat']
    rate = pit_tick_rate(tempo, tpb)
    cur_tick, cur_sec = 0, 0.0
    tempo_log = [(0, tempo, rate)]
    last_vol = [0] * 11                   # EXE clears the cache [0x371E+v] at start (25AF:025B)

    for tick, kind, v, a in events:
        if tick != cur_tick:
            cur_sec += (tick - cur_tick) / rate
            cur_tick = tick
        drv.now = cur_sec
        if kind == 'on':
            n, vol = a
            if last_vol[v] != vol:          # EXE 25AF:04D4 only resends a changed volume
                drv.set_voice_volume(v, vol)
                last_vol[v] = vol
            drv.note_on(v, n)
        elif kind == 'off':
            drv.note_off(v)
        elif kind == 'vol':
            drv.set_voice_volume(v, a[0])      # EXE 25AF:0554: does NOT update the note-on cache
        elif kind == 'prog':
            if a[0] < len(timbres):
                drv.set_voice_timbre(v, timbres[a[0]]['params'])
        elif kind == 'bend':
            drv.bend_voice_pitch(v, a[0])
        elif kind == 'tempo':
            num, den = a
            tempo = base * num + ((base * den) >> 7)
            rate = pit_tick_rate(tempo, tpb)
            tempo_log.append((tick, tempo, rate))
        elif kind == 'end':
            drv.all_off()
    return drv.writes, tempo_log, cur_sec


# ================================================================================================
# OPL2 emulator (YM3812). Structure follows Nuked-OPL3 (OPL2 subset): log-sin/exp ROM operator,
# 9-bit envelope with the chip's rate/shift tables, tremolo/vibrato LFOs, rhythm-mode phase tricks.
# ================================================================================================
def _roms():
    logsin = np.array([round(-math.log2(math.sin((i + 0.5) * math.pi / 512)) * 256) for i in range(256)],
                      dtype=np.int32)
    exp = np.array([round((2 ** ((255 - i) / 256)) * 1024) for i in range(256)], dtype=np.int32)
    ksl = np.array([0, 32, 40, 45, 48, 51, 53, 55, 56, 58, 59, 60, 61, 62, 63, 64], dtype=np.int32)
    return logsin, exp, ksl


LOGSIN, EXPROM, KSLROM = _roms()
MT = np.array([1, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 20, 24, 24, 30, 30], dtype=np.int32)
KSLSHIFT = np.array([8, 1, 2, 0], dtype=np.int32)
EG_INCSTEP = np.array([[0, 0, 0, 0], [1, 0, 0, 0], [1, 0, 1, 0], [1, 1, 1, 0]], dtype=np.int32)
# slot (0..17, register-offset order) -> channel; slot 0-2 = modulators ch0-2, 3-5 carriers ch0-2 ...
SLOT_CH = np.array([0, 1, 2, 0, 1, 2, 3, 4, 5, 3, 4, 5, 6, 7, 8, 6, 7, 8], dtype=np.int32)
CH_SLOT0 = np.array([0, 1, 2, 6, 7, 8, 12, 13, 14], dtype=np.int32)
CH_SLOT1 = np.array([3, 4, 5, 9, 10, 11, 15, 16, 17], dtype=np.int32)
REGOFF_SLOT = np.array([0, 1, 2, 3, 4, 5, -1, -1, 6, 7, 8, 9, 10, 11, -1, -1,
                        12, 13, 14, 15, 16, 17, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1], dtype=np.int32)


@njit(cache=True)
def _wav_out(wf, phase, env, logsin, exprom):
    phase &= 0x3FF
    neg = 0
    if wf == 0:
        if phase & 0x200:
            neg = 1
        if phase & 0x100:
            lvl = logsin[(phase & 0xFF) ^ 0xFF]
        else:
            lvl = logsin[phase & 0xFF]
    elif wf == 1:
        if phase & 0x200:
            lvl = 0x1000
        elif phase & 0x100:
            lvl = logsin[(phase & 0xFF) ^ 0xFF]
        else:
            lvl = logsin[phase & 0xFF]
    elif wf == 2:
        if phase & 0x100:
            lvl = logsin[(phase & 0xFF) ^ 0xFF]
        else:
            lvl = logsin[phase & 0xFF]
    else:
        if phase & 0x100:
            lvl = 0x1000
        else:
            lvl = logsin[phase & 0xFF]
    lvl += env << 3
    if lvl > 0x1FFF:
        lvl = 0x1FFF
    out = (exprom[lvl & 0xFF] << 1) >> (lvl >> 8)
    if neg:
        out = -out - 1
    return out


@njit(cache=True)
def opl2_render(nsamples, wt, wr, wv, logsin, exprom, kslrom, mt, kslshift, incstep,
                slot_ch, ch_slot0, ch_slot1, regoff_slot, chan_out):
    """wt: int64 sample index of each register write (sorted), wr/wv: reg/val.
    chan_out: float32[nsamples, 11] per-voice output (0-5 melodic, 6 BD, 7 SD, 8 TOM, 9 CYM, 10 HH),
    or melodic ch 6-8 in slots 6-8 when rhythm mode is off. Returns mixed float64 output."""
    regs = np.zeros(256, np.int32)
    # slot params
    s_mult = np.zeros(18, np.int32); s_ksr = np.zeros(18, np.int32); s_egt = np.zeros(18, np.int32)
    s_vib = np.zeros(18, np.int32); s_am = np.zeros(18, np.int32); s_tl = np.zeros(18, np.int32)
    s_ksl = np.zeros(18, np.int32); s_ar = np.zeros(18, np.int32); s_dr = np.zeros(18, np.int32)
    s_sl = np.zeros(18, np.int32); s_rr = np.zeros(18, np.int32); s_wf = np.zeros(18, np.int32)
    s_key = np.zeros(18, np.int32)          # bit0 normal, bit1 drum
    s_rout = np.full(18, 0x1FF, np.int32); s_gen = np.full(18, 3, np.int32)   # 0 att 1 dec 2 sus 3 rel
    s_phase = np.zeros(18, np.int64); s_out = np.zeros(18, np.int32); s_prout = np.zeros(18, np.int32)
    s_fbmod = np.zeros(18, np.int32); s_pout = np.zeros(18, np.int32)
    c_fnum = np.zeros(9, np.int32); c_block = np.zeros(9, np.int32); c_fb = np.zeros(9, np.int32)
    c_con = np.zeros(9, np.int32); c_kon = np.zeros(9, np.int32)
    rhy = 0; wse = 0; nts = 0; dam = 0; dvb = 0
    timer = 0; tremolopos = 0; vibpos = 0
    eg_timer = 0; eg_state = 0; eg_add = 0; eg_timer_lo = 0
    noise = 1
    out = np.zeros(nsamples, np.float64)
    wi = 0
    nw = wt.shape[0]
    for n in range(nsamples):
        # ---------------- register writes due now ----------------
        while wi < nw and wt[wi] <= n:
            r = wr[wi]; v = wv[wi]; wi += 1
            regs[r] = v
            if r == 0x01:
                wse = (v >> 5) & 1
            elif r == 0x08:
                nts = (v >> 6) & 1
            elif 0x20 <= r < 0x40 or 0x40 <= r < 0x60 or 0x60 <= r < 0x80 or 0x80 <= r < 0xA0 or 0xE0 <= r < 0x100:
                s = regoff_slot[r & 0x1F]
                if s >= 0:
                    g = r & 0xE0
                    if g == 0x20:
                        s_am[s] = (v >> 7) & 1; s_vib[s] = (v >> 6) & 1; s_egt[s] = (v >> 5) & 1
                        s_ksr[s] = (v >> 4) & 1; s_mult[s] = v & 0xF
                    elif g == 0x40:
                        s_ksl[s] = (v >> 6) & 3; s_tl[s] = v & 0x3F
                    elif g == 0x60:
                        s_ar[s] = (v >> 4) & 0xF; s_dr[s] = v & 0xF
                    elif g == 0x80:
                        s_sl[s] = (v >> 4) & 0xF
                        if s_sl[s] == 0xF:
                            s_sl[s] = 0x1F
                        s_rr[s] = v & 0xF
                    elif g == 0xE0:
                        s_wf[s] = v & 3 if wse else 0
            elif 0xA0 <= r <= 0xA8:
                c = r - 0xA0
                c_fnum[c] = (c_fnum[c] & 0x300) | v
            elif 0xB0 <= r <= 0xB8:
                c = r - 0xB0
                c_fnum[c] = (c_fnum[c] & 0xFF) | ((v & 3) << 8)
                c_block[c] = (v >> 2) & 7
                k = (v >> 5) & 1
                if k != c_kon[c]:
                    c_kon[c] = k
                    if k:
                        s_key[ch_slot0[c]] |= 1; s_key[ch_slot1[c]] |= 1
                    else:
                        s_key[ch_slot0[c]] &= ~1; s_key[ch_slot1[c]] &= ~1
            elif r == 0xBD:
                dam = (v >> 7) & 1; dvb = (v >> 6) & 1
                rhy = v & 0x3F
                if rhy & 0x20:
                    # BD: slots 12,15 ; SD: 16 ; TOM: 14 ; TC: 17 ; HH: 13
                    if rhy & 0x10:
                        s_key[12] |= 2; s_key[15] |= 2
                    else:
                        s_key[12] &= ~2; s_key[15] &= ~2
                    if rhy & 0x08:
                        s_key[16] |= 2
                    else:
                        s_key[16] &= ~2
                    if rhy & 0x04:
                        s_key[14] |= 2
                    else:
                        s_key[14] &= ~2
                    if rhy & 0x02:
                        s_key[17] |= 2
                    else:
                        s_key[17] &= ~2
                    if rhy & 0x01:
                        s_key[13] |= 2
                    else:
                        s_key[13] &= ~2
                else:
                    for s in range(12, 18):
                        s_key[s] &= ~2
            elif 0xC0 <= r <= 0xC8:
                c = r - 0xC0
                c_fb[c] = (v >> 1) & 7; c_con[c] = v & 1
        # ---------------- LFOs ----------------
        if tremolopos < 105:
            trem = tremolopos >> (2 if dam else 4)
        else:
            trem = (210 - tremolopos) >> (2 if dam else 4)
        vibshift = 0 if dvb else 1
        rhythm = (rhy & 0x20) != 0
        # ---------------- slots ----------------
        hh_b2 = 0; hh_b3 = 0; hh_b7 = 0; hh_b8 = 0; tc_b3 = 0; tc_b5 = 0
        for s in range(18):
            c = slot_ch[s]
            is_car = 1 if s == ch_slot1[c] else 0
            fnum = c_fnum[c]; block = c_block[c]
            # feedback (modulator of the channel)
            if c_fb[c] != 0:
                s_fbmod[s] = (s_prout[s] + s_out[s]) >> (9 - c_fb[c])
            else:
                s_fbmod[s] = 0
            s_prout[s] = s_out[s]
            # ---- envelope ----
            kslv = (kslrom[fnum >> 6] << 2) - ((8 - block) << 5)
            if kslv < 0:
                kslv = 0
            eg_out = s_rout[s] + (s_tl[s] << 2) + (kslv >> kslshift[s_ksl[s]]) + (trem if s_am[s] else 0)
            if eg_out > 0x1FF:
                eg_out = 0x1FF
            reset = 0
            reg_rate = 0
            gen = s_gen[s]
            if s_key[s] != 0 and gen == 3:
                reset = 1
                reg_rate = s_ar[s]
            elif gen == 0:
                reg_rate = s_ar[s]
            elif gen == 1:
                reg_rate = s_dr[s]
            elif gen == 2:
                if s_egt[s] == 0:
                    reg_rate = s_rr[s]
            else:
                reg_rate = s_rr[s]
            ksv = (block << 1) | ((fnum >> (9 - nts)) & 1)
            ks = ksv >> ((s_ksr[s] ^ 1) << 1)
            nonzero = reg_rate != 0
            rate = ks + (reg_rate << 2)
            rate_hi = rate >> 2
            rate_lo = rate & 3
            if rate_hi & 0x10:
                rate_hi = 0x0F
            eg_shift = rate_hi + eg_add
            shift = 0
            if nonzero:
                if rate_hi < 12:
                    if eg_state:
                        if eg_shift == 12:
                            shift = 1
                        elif eg_shift == 13:
                            shift = (rate_lo >> 1) & 1
                        elif eg_shift == 14:
                            shift = rate_lo & 1
                else:
                    shift = (rate_hi & 3) + incstep[rate_lo, eg_timer_lo]
                    if shift & 4:
                        shift = 3
                    if shift == 0:
                        shift = eg_state
            rout = s_rout[s]
            inc = 0
            eg_off = 0
            if reset and rate_hi == 0x0F:
                rout = 0
            if (s_rout[s] & 0x1F8) == 0x1F8:
                eg_off = 1
            if gen != 0 and reset == 0 and eg_off:
                rout = 0x1FF
            if gen == 0:
                if s_rout[s] == 0:
                    s_gen[s] = 1
                elif s_key[s] != 0 and shift > 0 and rate_hi != 0x0F:
                    inc = (~s_rout[s]) >> (4 - shift)
            elif gen == 1:
                if (s_rout[s] >> 4) == s_sl[s]:
                    s_gen[s] = 2
                elif eg_off == 0 and reset == 0 and shift > 0:
                    inc = 1 << (shift - 1)
            else:
                if eg_off == 0 and reset == 0 and shift > 0:
                    inc = 1 << (shift - 1)
            s_rout[s] = (rout + inc) & 0x1FF
            if reset:
                s_gen[s] = 0
            if s_key[s] == 0:
                s_gen[s] = 3
            # ---- phase ----
            f = fnum
            if s_vib[s]:
                rng = (f >> 7) & 7
                if (vibpos & 3) == 0:
                    rng = 0
                elif vibpos & 1:
                    rng >>= 1
                rng >>= vibshift
                if vibpos & 4:
                    rng = -rng
                f += rng
            basefreq = (f << block) >> 1
            ph = (s_phase[s] >> 9) & 0x3FF
            if reset:
                s_phase[s] = 0
            s_phase[s] = (s_phase[s] + ((basefreq * mt[s_mult[s]]) >> 1)) & 0x7FFFF
            pout = ph
            if s == 13:
                hh_b2 = (ph >> 2) & 1; hh_b3 = (ph >> 3) & 1; hh_b7 = (ph >> 7) & 1; hh_b8 = (ph >> 8) & 1
            if s == 17 and rhythm:
                tc_b3 = (ph >> 3) & 1; tc_b5 = (ph >> 5) & 1
            if rhythm and (s == 13 or s == 16 or s == 17):
                rm_xor = (hh_b2 ^ hh_b7) | (hh_b3 ^ tc_b5) | (tc_b3 ^ tc_b5)
                if s == 13:
                    pout = rm_xor << 9
                    if rm_xor ^ (noise & 1):
                        pout |= 0xD0
                    else:
                        pout |= 0x34
                elif s == 16:
                    pout = (hh_b8 << 9) | ((hh_b8 ^ (noise & 1)) << 8)
                else:
                    pout = (rm_xor << 9) | 0x80
            s_pout[s] = pout
            # ---- operator output ----
            if rhythm and c >= 6:
                if c == 6:
                    if is_car:
                        mod = 0 if c_con[6] else s_out[12]
                    else:
                        mod = s_fbmod[s]
                else:
                    mod = 0      # HH, SD, TOM, TC are unmodulated in rhythm mode
            else:
                if is_car:
                    mod = s_out[ch_slot0[c]]
                else:
                    mod = s_fbmod[s]
            s_out[s] = _wav_out(s_wf[s], pout + mod, eg_out, logsin, exprom)
        # noise LFSR
        nb = ((noise >> 14) ^ noise) & 1
        noise = (noise >> 1) | (nb << 22)
        # ---------------- mix ----------------
        acc = 0.0
        for c in range(9):
            if rhythm and c >= 6:
                continue
            if c_con[c]:
                val = s_out[ch_slot0[c]] + s_out[ch_slot1[c]]
            else:
                val = s_out[ch_slot1[c]]
            chan_out[n, c] = val
            acc += val
        if rhythm:
            bd = 2 * s_out[15]; hh = 2 * s_out[13]; sd = 2 * s_out[16]; tt = 2 * s_out[14]; tc = 2 * s_out[17]
            chan_out[n, 6] = bd; chan_out[n, 7] = sd; chan_out[n, 8] = tt; chan_out[n, 9] = tc; chan_out[n, 10] = hh
            acc += bd + hh + sd + tt + tc
        out[n] = acc
        # ---------------- timers ----------------
        if (timer & 0x3F) == 0x3F:
            tremolopos = (tremolopos + 1) % 210
        if (timer & 0x3FF) == 0x3FF:
            vibpos = (vibpos + 1) & 7
        timer += 1
        if eg_state:
            sh = 0
            while sh < 13 and ((eg_timer >> sh) & 1) == 0:
                sh += 1
            if sh > 12:
                eg_add = 0
            else:
                eg_add = sh + 1
            eg_timer_lo = eg_timer & 3
            eg_timer += 1
        eg_state ^= 1
    return out


def render_writes(writes, seconds, want_channels=False):
    n = int(math.ceil(seconds * OPL_RATE))
    wt = np.array([int(round(t * OPL_RATE)) for t, _, _ in writes], dtype=np.int64)
    wr = np.array([r for _, r, _ in writes], dtype=np.int32)
    wv = np.array([v for _, _, v in writes], dtype=np.int32)
    order = np.argsort(wt, kind='stable')
    chan = np.zeros((n, 11), np.float32)
    out = opl2_render(n, wt[order], wr[order], wv[order], LOGSIN, EXPROM, KSLROM, MT, KSLSHIFT, EG_INCSTEP,
                      SLOT_CH, CH_SLOT0, CH_SLOT1, REGOFF_SLOT, chan)
    return out, chan


def resample(x, src, dst):
    """Band-limited FFT resampling (whole signal)."""
    n = len(x)
    m = int(round(n * dst / src))
    X = np.fft.rfft(x)
    keep = m // 2 + 1
    Y = np.zeros(keep, dtype=complex)
    k = min(keep, len(X))
    Y[:k] = X[:k]
    # gentle roll-off in the top 5 % to avoid ringing at the cut
    ramp = int(k * 0.05)
    if ramp > 0:
        Y[k - ramp:k] *= np.linspace(1, 0, ramp)
    return np.fft.irfft(Y, m) * (m / n)


def write_wav(path, x, rate=OUT_RATE, peak_db=-1.0):
    x = np.asarray(x, dtype=np.float64)
    pk = np.max(np.abs(x)) if len(x) else 0
    g = (10 ** (peak_db / 20)) / pk if pk > 0 else 1.0
    y = np.clip(np.round(x * g * 32767), -32768, 32767).astype('<i2')
    with wave.open(path, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
        w.writeframes(y.tobytes())
    return g, pk


# ================================================================================================
# MIDI export (General MIDI approximation)
# ================================================================================================
GM_PROGRAM = {  # timbre name -> GM program (0-based)
    'frhorn1': 60,    # French Horn
    'strnlong': 48,   # String Ensemble 1
    'piano1': 0,      # Acoustic Grand Piano
    'trumpet1': 56,   # Trumpet
}
GM_DRUM = {6: 36, 7: 38, 8: None, 9: 49, 10: 42}   # BD, SD, TOM (pitched, see below), crash, closed HH


def _vlq(n):
    b = [n & 0x7F]
    n >>= 7
    while n:
        b.append(0x80 | (n & 0x7F))
        n >>= 7
    return bytes(reversed(b))


def tom_gm_note(n):
    """Map the song's tom note to the nearest GM tom (41 low floor .. 50 high tom)."""
    toms = [41, 43, 45, 47, 48, 50]
    return toms[max(0, min(5, (n - 36) // 3))] if n else 45


def export_midi(path, hdr, events, timbres):
    tpb = hdr['ticks_per_beat']
    us_per_beat = int(round(tpb / pit_tick_rate(hdr['base_tempo'], tpb) * 1e6))
    rng = hdr['pitch_bend_range']
    tracks = []
    # conductor
    t0 = bytearray()
    t0 += b'\x00\xFF\x03' + _vlq(len(b'Galactic Empire - EMPIRE.MDY')) + b'Galactic Empire - EMPIRE.MDY'
    t0 += b'\x00\xFF\x51\x03' + us_per_beat.to_bytes(3, 'big')
    t0 += b'\x00\xFF\x58\x04' + bytes([hdr['beats_per_measure'] or 4, 2, 24, 8])
    base = hdr['base_tempo']
    last = 0
    for tick, kind, v, a in events:
        if kind == 'tempo':
            # F0 7F 00 num den: tempo = base*num + base*den/128 (EXE 25AF:03DD), realised through
            # the PIT divisor, so the MIDI tempo is derived from the actual tick rate
            num, den = a
            tempo = base * num + ((base * den) >> 7)
            us = int(round(tpb / pit_tick_rate(tempo, tpb) * 1e6))
            t0 += _vlq(tick - last) + b'\xFF\x51\x03' + us.to_bytes(3, 'big')
            last = tick
    t0 += b'\x00\xFF\x2F\x00'
    tracks.append(bytes(t0))
    names = {6: 'Bass drum', 7: 'Snare', 8: 'Tom', 9: 'Cymbal', 10: 'Hi-hat'}
    end_tick = max(t for t, *_ in events)
    for voice in range(11):
        evs = [e for e in events if e[2] == voice]
        if not any(k == 'on' for _, k, _, _ in evs):
            continue
        ch = 9 if voice >= 6 else voice
        tr = []   # (tick, order, bytes)
        cur_prog = None
        label = names.get(voice)
        sounding = None
        cur_vol = 100
        if voice < 6:
            tr.append((0, 0, bytes([0xB0 | ch, 101, 0])))
            tr.append((0, 0, bytes([0xB0 | ch, 100, 0])))
            tr.append((0, 0, bytes([0xB0 | ch, 6, rng])))
            tr.append((0, 0, bytes([0xB0 | ch, 38, 0])))
        for tick, kind, _, a in evs:
            if kind == 'prog':
                cur_prog = a[0]
                if voice < 6:
                    nm = timbres[a[0]]['name'] if a[0] < len(timbres) else '?'
                    tr.append((tick, 1, bytes([0xC0 | ch, GM_PROGRAM.get(nm, 0)])))
            elif kind == 'on':
                n, vol = a
                if sounding is not None:
                    tr.append((tick, 0, bytes([0x80 | ch, sounding, 0])))
                if voice >= 6:
                    gm = tom_gm_note(n) if voice == 8 else GM_DRUM[voice]
                else:
                    gm = n
                tr.append((tick, 2, bytes([0x90 | ch, gm, max(1, min(127, vol))])))
                sounding = gm
            elif kind == 'off':
                if sounding is not None:
                    tr.append((tick, 0, bytes([0x80 | ch, sounding, 0])))
                    sounding = None
            elif kind == 'vol' and voice < 6:
                tr.append((tick, 1, bytes([0xB0 | ch, 11, min(127, a[0])])))   # expression
            elif kind == 'bend' and voice < 6:
                b = a[0]
                tr.append((tick, 1, bytes([0xE0 | ch, b & 0x7F, (b >> 7) & 0x7F])))
        if sounding is not None:
            tr.append((end_tick, 0, bytes([0x80 | ch, sounding, 0])))
        if voice < 6:
            nm = timbres[cur_prog]['name'] if cur_prog is not None and cur_prog < len(timbres) else 'default piano'
            label = 'Voice %d (%s)' % (voice, nm)
        tr.sort(key=lambda x: (x[0], x[1]))
        body = bytearray()
        body += b'\x00\xFF\x03' + _vlq(len(label)) + label.encode()
        last = 0
        for tick, _, msg in tr:
            body += _vlq(tick - last) + msg
            last = tick
        body += b'\x00\xFF\x2F\x00'
        tracks.append(bytes(body))
    with open(path, 'wb') as f:
        f.write(b'MThd' + struct.pack('>IHHH', 6, 1, len(tracks), tpb))
        for t in tracks:
            f.write(b'MTrk' + struct.pack('>I', len(t)) + t)


# ================================================================================================
# EMPIRE.MUS: PC-speaker effect bank
# ================================================================================================
def parse_speaker_bank(path):
    """Layout (EXE 2FCC:007B lookup, 395C:004D/00C6 player):
       repeat { u8 id; u8 b1; u8 b2; u8 b3;              (id 0xFF = end of bank)
                repeat { u16 freq_hz; u16 ticks; s16 slope_8_8 } until u16 0xFFFF }"""
    d = open(path, 'rb').read()
    p = 0
    fx = []
    while True:
        if p >= len(d):
            break
        fid = d[p]
        if fid == 0xFF:
            p += 2          # end marker: id byte 0xFF (+ 1 pad byte 0xFF: the bank ends FF FF)
            break
        hdrb = d[p + 1:p + 4]
        p += 4
        recs = []
        while True:
            w = struct.unpack_from('<H', d, p)[0]
            if w == 0xFFFF:
                p += 2
                break
            f, n, s = struct.unpack_from('<HHh', d, p)
            recs.append((f, n, s))
            p += 6
        fx.append({'id': fid, 'hdr': hdrb.hex(), 'records': recs})
    return fx, {'size': len(d), 'consumed': p, 'leftover': len(d) - p, 'tail': d[p:].hex()}


@njit(cache=True)
def _speaker_wave(f_per_sample, sr):
    """Band-limited (polyBLEP) 50 % square wave following a per-sample frequency (0 = silent)."""
    n = f_per_sample.shape[0]
    out = np.zeros(n)
    ph = 0.0
    for i in range(n):
        f = f_per_sample[i]
        if f <= 0.0:
            continue
        dt = f / sr
        ph += dt
        if ph >= 1.0:
            ph -= 1.0
        v = 1.0 if ph < 0.5 else -1.0
        t = ph
        if t < dt:
            x = t / dt
            v += x + x - x * x - 1.0
        elif t > 1.0 - dt:
            x = (t - 1.0) / dt
            v += x * x + x + x + 1.0
        t2 = ph - 0.5
        if t2 < 0:
            t2 += 1.0
        if t2 < dt:
            x = t2 / dt
            v -= x + x - x * x - 1.0
        elif t2 > 1.0 - dt:
            x = (t2 - 1.0) / dt
            v -= x * x + x + x + 1.0
        out[i] = v
    return out


def speaker_effect_freqs(recs):
    """Emulates ISR 395C:00C6 at the 1000.15 Hz timer (PIT divisor 0x4A9 = 1193).
    Per tick: if freq==0 speaker off; else tone = 0x1234DD / freq (skipped if freq <= 0x12, the speaker
    keeps its previous tone), then freq += slope (8.8 fixed point, fraction kept); then the tick
    counter: if 0 load next record (or stop on 0xFFFF) else count down. A record lasts ticks+1."""
    out = []
    if not recs:
        return np.zeros(0)
    idx = 0
    freq, cnt, slope = recs[0]
    frac = 0
    tone = 0.0            # current speaker frequency in Hz (0 = off)
    spk_on = False
    guard = 0
    while True:
        guard += 1
        if guard > 2_000_000:
            break
        if freq == 0:
            spk_on = False
        else:
            old = freq
            acc = ((freq & 0xFFFF) << 8 | frac) + slope          # 24-bit 16.8 add, as ADD/ADC
            acc &= 0xFFFFFF
            frac = acc & 0xFF
            freq = (acc >> 8) & 0xFFFF
            if old > 0x12:
                div = 0x1234DD // old
                if div <= 0xFFFF:
                    tone = PIT_HZ / div
                    spk_on = True
        out.append(tone if spk_on else 0.0)
        if cnt == 0:
            idx += 1
            if idx >= len(recs):
                break
            freq, cnt, slope = recs[idx]
            frac = 0
        else:
            cnt -= 1
    return np.array(out)


# Effect id NN = speaker replacement of the sample "*NN<name>.SND" of the MONDE sound table
# (EMPIRE.EXE 20C2:0083..00C4 derives NN from the two digits and calls 2FCC:007B)
SPEAKER_NAMES = {0: 'ETOU', 1: 'SIFFLE2', 2: 'MORTH', 3: 'ATAK3', 4: 'ATAK1', 5: 'BEBE', 6: 'EXPLO',
                 7: 'CHOC1', 8: 'DRING'}

SPK_TICK_HZ = PIT_HZ / 0x4A9      # 395C:00B1 reprograms PIT channel 0 to divisor 0x4A9 -> 1000.15 Hz


def render_speaker(recs, sr=OUT_RATE):
    fr = speaker_effect_freqs(recs)
    n = int(len(fr) * sr / SPK_TICK_HZ)
    idx = np.minimum((np.arange(n) * SPK_TICK_HZ / sr).astype(np.int64), len(fr) - 1)
    w = _speaker_wave(fr[idx].astype(np.float64), float(sr))
    return w, fr


# ================================================================================================
# diagnostics images
# ================================================================================================
def spectrogram_png(path, x, sr, title_rows=None, seconds=None, fmax=8000):
    from PIL import Image, ImageDraw
    if seconds is not None:
        x = x[:int(seconds * sr)]
    nfft, hop = 2048, 512
    nfr = max(1, (len(x) - nfft) // hop)
    win = np.hanning(nfft)
    frames = np.lib.stride_tricks.sliding_window_view(x, nfft)[::hop][:nfr] * win
    S = np.abs(np.fft.rfft(frames, axis=1))
    kmax = int(fmax / (sr / nfft))
    S = 20 * np.log10(S[:, :kmax] + 1e-9)
    S -= S.max()
    img = np.clip((S + 80) / 80, 0, 1)
    img = (img.T[::-1] * 255).astype(np.uint8)
    # log-frequency remap to 400 rows
    H = 400
    fr = np.geomspace(40, fmax, H)[::-1]
    rows = np.clip((kmax - 1 - (fr / (sr / nfft))).astype(int), 0, kmax - 1)
    img = img[rows]
    W = min(1600, img.shape[1])
    im = Image.fromarray(img).resize((W, H))
    # waveform strip
    wav_h = 120
    env = np.zeros(W)
    step = len(x) / W
    for i in range(W):
        seg = x[int(i * step):int((i + 1) * step)]
        env[i] = np.max(np.abs(seg)) if len(seg) else 0
    env /= env.max() if env.max() > 0 else 1
    canvas = Image.new('RGB', (W, H + wav_h + 20), (0, 0, 0))
    canvas.paste(im.convert('RGB').point(lambda v: v), (0, 20))
    dr = ImageDraw.Draw(canvas)
    for i in range(W):
        h = int(env[i] * (wav_h / 2 - 2))
        dr.line([(i, H + 20 + wav_h // 2 - h), (i, H + 20 + wav_h // 2 + h)], fill=(80, 200, 120))
    dur = len(x) / sr
    for f in (100, 250, 500, 1000, 2000, 4000):
        y = 20 + int(np.argmin(np.abs(fr - f)))
        dr.text((2, y - 6), '%d Hz' % f, fill=(255, 255, 0))
    for s in range(0, int(dur) + 1, max(1, int(dur / 10))):
        xx = int(s / dur * W)
        dr.text((xx + 2, 4), '%ds' % s, fill=(255, 255, 255))
    canvas.save(path)


# ================================================================================================
def main():
    do_wav = '--no-wav' not in sys.argv
    os.makedirs(OUT, exist_ok=True)
    report = []

    timbres, tinfo = parse_tbr(TBR_PATH)
    report.append('TBR: %s' % tinfo)
    for i, t in enumerate(timbres):
        report.append('  timbre %d %-9s op0=%s op1=%s waves=%d,%d' % (i, t['name'], t['params'][0:13],
                                                                     t['params'][13:26], t['wave0'], t['wave1']))
    hdr, events, minfo = parse_mdy(MDY_PATH)
    report.append('MDY header: %s' % hdr)
    report.append('MDY parse: %s' % minfo)
    # statistics
    from collections import Counter, defaultdict
    kinds = Counter(k for _, k, _, _ in events)
    report.append('event kinds: %s' % dict(kinds))
    notes = defaultdict(list)
    progs = defaultdict(list)
    for t, k, v, a in events:
        if k == 'on':
            notes[v].append(a[0])
        if k == 'prog':
            progs[v].append((t, a[0]))
    for v in sorted(notes):
        report.append('  voice %2d: %4d notes, range %d..%d, programs %s' % (
            v, len(notes[v]), min(notes[v]), max(notes[v]),
            [(t, timbres[p]['name'] if p < len(timbres) else p) for t, p in progs[v]]))
    tempos = [(t, a) for t, k, _, a in events if k == 'tempo']
    report.append('tempo events: %s' % tempos)

    writes, tempo_log, song_sec = drive_song(hdr, events, timbres)
    tick_rate = tempo_log[-1][2]
    report.append('tempo log (tick, tempo, ticks/s): %s' % tempo_log)
    report.append('song length: %.3f s (%d ticks), %d OPL writes' % (song_sec, events[-1][0], len(writes)))

    export_midi(os.path.join(OUT, 'EMPIRE_MDY.mid'), hdr, events, timbres)

    fx, sinfo = parse_speaker_bank(MUS_PATH)
    report.append('MUS (speaker bank): %s, %d effects' % (sinfo, len(fx)))
    fxdir = os.path.join(OUT, 'EMPIRE_MUS_speaker')
    os.makedirs(fxdir, exist_ok=True)
    allfx = []
    for e in fx:
        w, fr = render_speaker(e['records'])
        dur = len(fr) / SPK_TICK_HZ
        nz = fr[fr > 0]
        e['duration'] = dur
        e['fmin'] = float(nz.min()) if len(nz) else 0
        e['fmax'] = float(nz.max()) if len(nz) else 0
        nm = SPEAKER_NAMES.get(e['id'], 'unknown')
        report.append('  fx id %3d (%-8s) hdr %s: %3d records, %.3f s, %.0f..%.0f Hz' % (
            e['id'], nm, e['hdr'], len(e['records']), dur, e['fmin'], e['fmax']))
        if do_wav:
            write_wav(os.path.join(fxdir, 'fx_%02d_%s.wav' % (e['id'], nm)), w * 0.5, peak_db=-6.0)
            allfx.append(w)
            allfx.append(np.zeros(int(0.6 * OUT_RATE)))
    if do_wav and allfx:
        cat = np.concatenate(allfx)
        write_wav(os.path.join(OUT, 'EMPIRE_MUS_speaker_all.wav'), cat * 0.5, peak_db=-6.0)
        spectrogram_png(os.path.join(OUT, 'EMPIRE_MUS_speaker_all.png'), cat, OUT_RATE)

    if do_wav:
        tail = 3.0
        raw, chan = render_writes(writes, song_sec + tail)
        y = resample(raw, OPL_RATE, OUT_RATE)
        g, pk = write_wav(os.path.join(OUT, 'EMPIRE_MDY_adlib.wav'), y)
        report.append('WAV: raw peak %.0f (OPL units), gain %.3g, %d samples @44.1k (%.2f s)' % (
            pk, g, len(y), len(y) / OUT_RATE))
        # per-voice activity (RMS) for the report
        rms = np.sqrt(np.mean(chan.astype(np.float64) ** 2, axis=0))
        report.append('per-voice RMS (OPL units, 0-5 melodic, 6 BD, 7 SD, 8 TOM, 9 CYM, 10 HH): %s' %
                      ', '.join('%.0f' % r for r in rms))
        spectrogram_png(os.path.join(OUT, 'EMPIRE_MDY_adlib_first40s.png'), y, OUT_RATE, seconds=40)
        spectrogram_png(os.path.join(OUT, 'EMPIRE_MDY_adlib_full.png'), y, OUT_RATE)
    txt = '\n'.join(report)
    print(txt)
    with open(os.path.join(OUT, 'music_report.txt'), 'w', encoding='utf-8') as f:
        f.write(txt + '\n')


if __name__ == '__main__':
    main()
