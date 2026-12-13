// LZEXE 0.90 / 0.91 unpacker. Writes a plain MZ executable plus a flat load image (.bin).
using System;
using System.Collections.Generic;
using System.IO;

static class UnLzexe
{
    static byte[] f; static int fp; static int bitBuf, bitCnt;
    static int W(byte[] b, int o) { return b[o] | (b[o + 1] << 8); }
    static int NextWord() { int w = W(f, fp); fp += 2; return w; }
    static int GetBit()
    {
        int b = bitBuf & 1;
        if (--bitCnt == 0) { bitBuf = NextWord(); bitCnt = 16; } else bitBuf >>= 1;
        return b;
    }

    static void Main(string[] args)
    {
        f = File.ReadAllBytes(args[0]);
        int hdrPara = W(f, 8), initCS = W(f, 0x16);
        string sig = System.Text.Encoding.ASCII.GetString(f, 0x1C, 4);
        int lz = (hdrPara + initCS) * 16;            // LZEXE info block (CS:0)
        int ip = W(f, lz), cs = W(f, lz + 2), sp = W(f, lz + 4), ss = W(f, lz + 6);
        int cmpPara = W(f, lz + 8);

        // relocations
        var relocs = new List<int[]>();
        if (sig == "LZ09")
        {
            int p = lz + 0x19D, seg = 0;
            for (int i = 0; i < 16; i++, seg += 0x1000)
            {
                int n = W(f, p); p += 2;
                for (int k = 0; k < n; k++) { relocs.Add(new[] { W(f, p), seg }); p += 2; }
            }
        }
        else // LZ91
        {
            int p = lz + 0x158, seg = 0, off = 0;
            for (;;)
            {
                int span = f[p++];
                if (span == 0)
                {
                    span = W(f, p); p += 2;
                    if (span == 0) { seg += 0x0FFF; continue; }
                    if (span == 1) break;
                }
                off += span; seg += (off & ~0x0F) >> 4; off &= 0x0F;
                relocs.Add(new[] { off, seg });
            }
        }

        // decompress
        fp = (hdrPara + initCS - cmpPara) * 16;
        bitBuf = NextWord(); bitCnt = 16;
        var o = new List<byte>(1 << 20);
        for (;;)
        {
            if (GetBit() != 0) { o.Add(f[fp++]); continue; }
            int len, span;
            if (GetBit() == 0)
            {
                len = GetBit() << 1; len |= GetBit(); len += 2;
                span = f[fp++] | 0xFF00;
            }
            else
            {
                span = f[fp++]; len = f[fp++];
                span |= ((len & ~0x07) << 5) | 0xE000;
                len = (len & 0x07) + 2;
                if (len == 2)
                {
                    len = f[fp++];
                    if (len == 0) break;
                    if (len == 1) continue;
                    len++;
                }
            }
            int s = (short)span;
            for (; len > 0; len--) o.Add(o[o.Count + s]);
        }
        byte[] img = o.ToArray();

        // plain MZ
        int nrel = relocs.Count;
        int hdrBytes = (0x1C + nrel * 4 + 15) & ~15;
        int total = hdrBytes + img.Length;
        var h = new byte[hdrBytes];
        Action<int, int> put = (a, v) => { h[a] = (byte)v; h[a + 1] = (byte)(v >> 8); };
        h[0] = (byte)'M'; h[1] = (byte)'Z';
        put(2, total % 512); put(4, (total + 511) / 512); put(6, nrel); put(8, hdrBytes / 16);
        put(0x0A, W(f, 0x0A)); put(0x0C, 0xFFFF); put(0x0E, ss); put(0x10, sp);
        put(0x14, ip); put(0x16, cs); put(0x18, 0x1C);
        for (int i = 0; i < nrel; i++) { put(0x1C + i * 4, relocs[i][0]); put(0x1E + i * 4, relocs[i][1]); }
        using (var w = File.Create(args[1])) { w.Write(h, 0, h.Length); w.Write(img, 0, img.Length); }
        File.WriteAllBytes(Path.ChangeExtension(args[1], ".bin"), img);

        // any overlay appended after the packed program?
        int packedEnd = (W(f, 4) - (W(f, 2) != 0 ? 1 : 0)) * 512 + W(f, 2);
        Console.WriteLine("{0}: {1} image={2} bytes relocs={3} entry={4:X4}:{5:X4} stack={6:X4}:{7:X4} overlay={8}",
            Path.GetFileName(args[0]), sig, img.Length, nrel, cs, ip, ss, sp, f.Length - packedEnd);
    }
}
