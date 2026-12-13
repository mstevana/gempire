"""AGE .IMD (pre-Gob "IMD" delta video, INTRO.EXE player 0578:0006, frame decoder 0422:0002) -> PNG/GIF.

File layout:
  u16 count                       number of frame records + 1 (the player loops count-1 times after frame 0)
  u16 size0; u8 frame0[size0]     frame 0 = u8 ?, 768-byte palette block (ignored by the player: it
                                  loads <name>.CLT from INTRO.STK instead), then the picture data
                                  -> the decoder is called on frame0 + 0x301
  repeat: u16 prevSize; u16 size; u8 frame[size]   (prevSize = size of the previous record: back link)
  u16 lastSize                    trailing back link
Picture data (written straight to A000:0000, 320x200):
  u8 type: 2 = raw 64000 bytes
           else (1) = delta: until 64000 pixels done: b = byte;
                      b & 0x80 -> copy (b & 0x7F) + 1 literal pixels; else skip b + 1 pixels (unchanged)
Timing: 108C:0003(30) sets a 1000/30 = 33 ms frame period (max 30 fps). ESC aborts.
usage: python imd2png.py   (all ../original age/*.IMD -> assets/video/)
"""
import os, sys, struct, glob
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
ORIG = os.path.join(os.path.dirname(ROOT), 'original age')
OUT = os.path.join(ROOT, 'assets', 'video')
sys.path.insert(0, HERE)
import ims2png


def frames(d):
    count, sz = struct.unpack_from('<HH', d, 0)
    recs = [(4, sz)]
    p = 4 + sz
    while p + 4 <= len(d):
        prev, sz = struct.unpack_from('<HH', d, p)
        recs.append((p + 4, sz)); p += 4 + sz
    return count, recs, p


def decode(buf, src, pos):
    t = src[pos]; pos += 1
    if t == 2:
        buf[:] = src[pos:pos + 64000]; return
    n = 0; di = 0
    while n < 64000:
        b = src[pos]; pos += 1
        if b & 0x80:
            c = (b & 0x7F) + 1
            buf[di:di + c] = src[pos:pos + c]; pos += c; di += c; n += c
        else:
            di += b + 1; n += b + 1


def main():
    os.makedirs(OUT, exist_ok=True)
    rep = []
    for f in sorted(glob.glob(os.path.join(ORIG, '*.IMD'))):
        name = os.path.basename(f)[:-4]
        d = open(f, 'rb').read()
        count, recs, end = frames(d)
        pal = ims2png.load_clt(os.path.join(ROOT, 'extracted', 'INTRO', name + '.CLT'))
        flat = [c for rgb in pal for c in rgb]
        buf = bytearray(64000); ims = []
        for i, (off, sz) in enumerate(recs):
            decode(buf, d, off + (0x301 if i == 0 else 0))
            im = Image.frombytes('P', (320, 200), bytes(buf)); im.putpalette(flat)
            ims.append(im)
        ims[0].save(os.path.join(OUT, name + '_000.png'))
        # contact sheet: every k-th frame, 8 columns at half size
        k = max(1, len(ims) // 32)
        pick = ims[::k][:32]
        sheet = Image.new('RGB', (8 * 160, ((len(pick) + 7) // 8) * 100))
        for j, im in enumerate(pick):
            sheet.paste(im.convert('RGB').resize((160, 100)), ((j % 8) * 160, (j // 8) * 100))
        sheet.save(os.path.join(OUT, name + '_sheet.png'))
        ims[0].save(os.path.join(OUT, name + '.gif'), save_all=True, append_images=ims[1:], duration=67, loop=0)
        line = '%s.IMD: %d bytes, header count %d, %d frame records (frame0 %d bytes, raw), end %d, frame period 33 ms (30 fps max), palette %s.CLT' % (
            name, len(d), count, len(recs), recs[0][1], end, name)
        rep.append(line); print(line)
    open(os.path.join(OUT, 'video_report.txt'), 'w').write('\n'.join(rep) + '\n')


if __name__ == '__main__':
    main()
