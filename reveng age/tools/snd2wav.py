"""AGE/GE .SND -> WAV (8-bit unsigned mono).

Header (loader INTRO 0D51:04A7, same routine in EMPIRE/DEMO):
  u8  flags      low 7 bits = volume/shift parameter stored at sample+0x0E (0 -> 8); AGE files use 0x88
  u24 length     big-endian sample count (GE files have flags 0, so GE docs read it as u16 0 + u16be)
  u16 rate       big-endian, Hz (timer divisor = 0x1234DC / rate)
  s8  pcm[length]
usage: python snd2wav.py [out_dir]   (converts reveng age/extracted/*/*.SND)
"""
import os, sys, glob, wave, hashlib
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def read_snd(d):
    flags = d[0]; n = (d[1] << 16) | (d[2] << 8) | d[3]; rate = (d[4] << 8) | d[5]
    return flags, rate, d[6:6 + n]

def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'assets', 'sounds')
    os.makedirs(out, exist_ok=True)
    for p in sorted(glob.glob(os.path.join(ROOT, 'extracted', '*', '*.SND'))):
        d = open(p, 'rb').read(); flags, rate, pcm = read_snd(d)
        arch = os.path.basename(os.path.dirname(p)); name = os.path.basename(p)[:-4]
        fn = os.path.join(out, '%s_%s.wav' % (arch, name))
        w = wave.open(fn, 'wb'); w.setnchannels(1); w.setsampwidth(1); w.setframerate(rate)
        w.writeframes(bytes((b + 128) & 255 for b in pcm)); w.close()
        print('%-6s %-8s flags=%02X rate=%5d samples=%6d %.2fs file=%d' % (arch, name, flags, rate, len(pcm), len(pcm) / rate, len(d)))

if __name__ == '__main__':
    main()
