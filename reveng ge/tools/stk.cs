// Coktel Vision STK archive extractor (Galactic Empire, 1990).
// Format: u16 count; count * { char name[13]; u32 size; u32 offset; u8 packed; } then data.
// packed==1 -> u32 unpackedSize followed by LZSS stream (4K ring, init 0x20, start 4078).
using System;
using System.IO;
using System.Text;

static class Stk
{
    public static byte[] Unpack(byte[] src, int pos, int avail)
    {
        int outSize = BitConverter.ToInt32(src, pos);
        pos += 4;
        int end = pos + avail - 4;
        var dst = new byte[outSize];
        var ring = new byte[4096];
        for (int i = 0; i < 4078; i++) ring[i] = 0x20;
        int ri = 4078, o = 0, cmd = 0;
        while (o < outSize && pos < end)
        {
            cmd >>= 1;
            if ((cmd & 0x100) == 0) { cmd = src[pos++] | 0xFF00; }
            if ((cmd & 1) != 0)
            {
                byte b = src[pos++];
                dst[o++] = b; ring[ri] = b; ri = (ri + 1) & 4095;
            }
            else
            {
                int off = src[pos] | ((src[pos + 1] & 0xF0) << 4);
                int len = (src[pos + 1] & 0x0F) + 3;
                pos += 2;
                for (int i = 0; i < len && o < outSize; i++)
                {
                    byte b = ring[(off + i) & 4095];
                    dst[o++] = b; ring[ri] = b; ri = (ri + 1) & 4095;
                }
            }
        }
        return dst;
    }

    static void Main(string[] args)
    {
        string outDir = args[1];
        Directory.CreateDirectory(outDir);
        byte[] d = File.ReadAllBytes(args[0]);
        int n = BitConverter.ToUInt16(d, 0);
        var list = new StringBuilder();
        for (int i = 0; i < n; i++)
        {
            int e = 2 + i * 22;
            string name = Encoding.ASCII.GetString(d, e, 13);
            int z = name.IndexOf('\0'); if (z >= 0) name = name.Substring(0, z);
            int size = BitConverter.ToInt32(d, e + 13);
            int off = BitConverter.ToInt32(d, e + 17);
            int packed = d[e + 21];
            byte[] data;
            if (packed != 0) data = Unpack(d, off, size);
            else { data = new byte[size]; Array.Copy(d, off, data, 0, size); }
            File.WriteAllBytes(Path.Combine(outDir, name), data);
            list.AppendFormat("{0,-13} off={1,8} stored={2,7} packed={3} out={4}\n", name, off, size, packed, data.Length);
        }
        File.WriteAllText(Path.Combine(outDir, "_index.txt"), list.ToString());
        Console.Write(list);
    }
}
