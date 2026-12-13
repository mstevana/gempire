"""AGE .IMS (256-colour, LZSS) + .CLT (768-byte 6-bit VGA palette) -> PNG.

IMS header (decoder INTRO 1049:00EF, EMPIRE/DEMO equivalent):
  u8 1, u8 2, u8 type   type 1 = LZSS packed, type 2 = raw (blitted from +3)
  u32 unpackedSize      (always 64000 = 320x200)
  LZSS stream: same Coktel LZSS as the STK archives (4096 ring filled with 0x20, write pos 0xFEE,
  flag byte LSB first, 1 = literal; 0 = 2 bytes: off = lo | (hi & 0xF0) << 4, len = (hi & 0x0F) + 3).
  Colour 0 is transparent unless the caller asks for opaque drawing.

usage: python ims2png.py <file.IMS> <file.CLT|-> <out.png> [--sheet RXY out_dir]
       python ims2png.py --all <extracted_root> <out_dir>
"""
import sys, os, struct
from PIL import Image

def lzss(src, pos, outsize):
    ring = bytearray(b'\x20' * 4096); r = 0xFEE
    out = bytearray(); flags = 0
    while len(out) < outsize and pos < len(src):
        flags >>= 1
        if not flags & 0x100:
            flags = src[pos] | 0xFF00; pos += 1
        if flags & 1:
            c = src[pos]; pos += 1
            out.append(c); ring[r] = c; r = (r + 1) & 0xFFF
        else:
            if pos + 1 >= len(src): break
            lo, hi = src[pos], src[pos + 1]; pos += 2
            off = lo | ((hi & 0xF0) << 4); n = (hi & 0x0F) + 3
            for k in range(n):
                c = ring[(off + k) & 0xFFF]
                out.append(c); ring[r] = c; r = (r + 1) & 0xFFF
    return bytes(out[:outsize]), pos

def decode_ims(data):
    assert data[0] == 1 and data[1] == 2, 'not an IMS'
    if data[2] == 2:
        return data[3:3 + 64000]
    size = struct.unpack_from('<I', data, 3)[0]
    pix, end = lzss(data, 7, size)
    return pix

def load_clt(path):
    if not path or path == '-':
        return [ (i, i, i) for i in range(256)]
    d = open(path, 'rb').read()
    return [tuple(min(255, (d[i * 3 + k] & 0x3F) * 255 // 63) for k in range(3)) for i in range(256)]

def to_png(pix, pal, out, w=320):
    h = len(pix) // w
    im = Image.new('P', (w, h)); im.putdata(pix[:w * h])
    flat = [c for rgb in pal for c in rgb]
    im.putpalette(flat); im.save(out)
    return im

def read_rxy(path):
    d = open(path, 'rb').read(); n = struct.unpack_from('<H', d)[0]
    return [struct.unpack_from('<hhhh', d, 2 + 8 * i) for i in range(n)]

if __name__ == '__main__':
    if sys.argv[1] == '--one':
        _, _, ims, clt, out = sys.argv[:5]
        to_png(decode_ims(open(ims, 'rb').read()), load_clt(clt), out)
