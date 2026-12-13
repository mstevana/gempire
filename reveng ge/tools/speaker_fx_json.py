"""Export the PC-speaker effect bank EMPIRE.MUS as JSON for the remake (remake/data/sounds/speaker_fx.json).

Format and player: reveng ge/docs/format_music.md "EMPIRE.MUS = PC-speaker effect bank" (lookup 2FCC:007B,
player 395C:004D + ISR 395C:00C6). Each effect is a list of [freq_hz, ticks, slope_8_8] records; the
remake's SpeakerFx (scripts/speaker_fx.gd) runs them like the ISR at 1000.15 Hz.
Run: python reveng ge/tools/speaker_fx_json.py
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import music  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', '..', 'remake', 'data', 'sounds', 'speaker_fx.json')


def main():
    fx, info = music.parse_speaker_bank(music.MUS_PATH)
    assert info['leftover'] == 0, info
    data = {
        'source': 'EMPIRE/EMPIRE.MUS (%d bytes), see reveng ge/docs/format_music.md' % info['size'],
        'tick_hz': music.PIT_HZ / 0x4A9,
        'effects': {str(e['id']): [list(r) for r in e['records']] for e in fx},
    }
    with open(OUT, 'w', encoding='utf-8') as f:
        json.dump(data, f, separators=(',', ':'))
    print('wrote', os.path.normpath(OUT), len(fx), 'effects')


if __name__ == '__main__':
    main()
