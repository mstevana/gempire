// Galactic Empire asset converter: .3D -> OBJ/MTL + preview sheet, .SND -> WAV,
// raw 320x200 .BIN + .PAL -> PNG, text (.PGM/.HLP/.DAT dialogue) -> UTF-8.
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Linq;
using System.Text;

class Model
{
    public string Name;
    public int[] Header = new int[10];
    public List<int[]> V = new List<int[]>();
    public List<int[]> F = new List<int[]>();   // indices...
    public List<int> FColor = new List<int>();
    public List<int> FFlag = new List<int>();
    public List<int[]> Groups = new List<int[]>();

    static int S(byte[] d, int o) { return (short)(d[o] | (d[o + 1] << 8)); }

    public static Model Load(string path)
    {
        var d = File.ReadAllBytes(path);
        var m = new Model { Name = Path.GetFileNameWithoutExtension(path) };
        for (int i = 0; i < 10; i++) m.Header[i] = S(d, i * 2);
        int nv = m.Header[2], nf = m.Header[3], ng = m.Header[4];
        int p = 20;
        for (int i = 0; i < nv; i++, p += 6) m.V.Add(new[] { S(d, p), S(d, p + 2), S(d, p + 4) });
        for (int i = 0; i < nf; i++, p += 12)
        {
            int n = S(d, p);
            var idx = new int[n];
            for (int k = 0; k < n; k++) idx[k] = d[p + 2 + k];
            m.F.Add(idx); m.FFlag.Add(d[p + 10]); m.FColor.Add(d[p + 11]);
        }
        for (int g = 0; g < ng && p + 6 <= d.Length; g++)
        {
            var grp = new List<int> { S(d, p), S(d, p + 2) }; p += 4;
            while (p + 2 <= d.Length) { int r = S(d, p); p += 2; if (r == -1) break; grp.Add(r); }
            m.Groups.Add(grp.ToArray());
        }
        return m;
    }
}

static class Conv
{
    public static readonly int[] Ega = {
        0x000000,0x0000AA,0x00AA00,0x00AAAA,0xAA0000,0xAA00AA,0xAA5500,0xAAAAAA,
        0x555555,0x5555FF,0x55FF55,0x55FFFF,0xFF5555,0xFF55FF,0xFFFF55,0xFFFFFF };
    static Encoding Cp437 = Encoding.GetEncoding(437);

    static void WriteObj(Model m, string dir)
    {
        var sb = new StringBuilder();
        sb.AppendFormat("# {0}  header: {1}\nmtllib ega.mtl\n", m.Name, string.Join(" ", m.Header));
        // original is Y-down; (x,-y,-z) = 180° about X so models stand upright without mirroring
        foreach (var v in m.V) sb.AppendFormat("v {0} {1} {2}\n", v[0], -v[1], -v[2]);
        for (int i = 0; i < m.F.Count; i++)
        {
            sb.AppendFormat("usemtl c{0}\n", m.FColor[i] & 15);
            var f = m.F[i];
            sb.Append(f.Length == 2 ? "l" : "f");
            foreach (var k in f) sb.Append(" " + (k + 1));
            sb.Append('\n');
        }
        File.WriteAllText(Path.Combine(dir, m.Name + ".obj"), sb.ToString());
    }

    static void WriteMtl(string dir)
    {
        var sb = new StringBuilder();
        for (int i = 0; i < 16; i++)
        {
            int c = Ega[i];
            sb.AppendFormat(System.Globalization.CultureInfo.InvariantCulture, "newmtl c{0}\nKd {1:0.###} {2:0.###} {3:0.###}\n", i,
                ((c >> 16) & 255) / 255.0, ((c >> 8) & 255) / 255.0, (c & 255) / 255.0);
        }
        File.WriteAllText(Path.Combine(dir, "ega.mtl"), sb.ToString());
    }

    // simple painter's-algorithm render of a model into a cell
    static void Render(Graphics g, Model m, RectangleF cell)
    {
        if (m.V.Count == 0) return;
        double ay = 0.6, ax = 0.35;
        Func<int[], double[]> rot = v =>
        {
            double x = v[0], y = v[1], z = v[2];
            double x1 = x * Math.Cos(ay) + z * Math.Sin(ay), z1 = -x * Math.Sin(ay) + z * Math.Cos(ay);
            double y1 = y * Math.Cos(ax) - z1 * Math.Sin(ax), z2 = y * Math.Sin(ax) + z1 * Math.Cos(ax);
            return new[] { x1, y1, z2 };
        };
        var P = m.V.Select(rot).ToArray();
        double minx = P.Min(p => p[0]), maxx = P.Max(p => p[0]), miny = P.Min(p => p[1]), maxy = P.Max(p => p[1]);
        double sc = Math.Min((cell.Width - 10) / Math.Max(1, maxx - minx), (cell.Height - 24) / Math.Max(1, maxy - miny));
        double cx = cell.X + cell.Width / 2 - (minx + maxx) / 2 * sc, cy = cell.Y + 4 + (cell.Height - 20) / 2 - (miny + maxy) / 2 * sc;
        var order = Enumerable.Range(0, m.F.Count)
            .OrderByDescending(i => m.F[i].Where(k => k < P.Length).Select(k => P[k][2]).DefaultIfEmpty(0).Average()).ToList();
        foreach (int i in order)
        {
            var pts = m.F[i].Where(k => k < P.Length).Select(k => new PointF((float)(cx + P[k][0] * sc), (float)(cy + P[k][1] * sc))).ToArray();
            var col = Color.FromArgb(255, Color.FromArgb(Ega[m.FColor[i] & 15]));
            if (pts.Length >= 3)
            {
                using (var b = new SolidBrush(col)) g.FillPolygon(b, pts);
                g.DrawPolygon(Pens.Black, pts);
            }
            else if (pts.Length == 2) using (var pen = new Pen(col, 2)) g.DrawLine(pen, pts[0], pts[1]);
        }
        g.DrawString(m.Name, SystemFonts.DefaultFont, Brushes.White, cell.X + 2, cell.Bottom - 16);
    }

    static void Sheet(List<Model> models, string file)
    {
        int cols = 10, cw = 140, ch = 140, rows = (models.Count + cols - 1) / cols;
        using (var bmp = new Bitmap(cols * cw, rows * ch))
        using (var g = Graphics.FromImage(bmp))
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.Clear(Color.FromArgb(40, 44, 60));
            for (int i = 0; i < models.Count; i++)
            {
                var cell = new RectangleF((i % cols) * cw, (i / cols) * ch, cw, ch);
                g.DrawRectangle(Pens.DimGray, cell.X, cell.Y, cell.Width, cell.Height);
                try { Render(g, models[i], cell); } catch { }
            }
            bmp.Save(file, ImageFormat.Png);
        }
    }

    static void Wav(string src, string dst)
    {
        var d = File.ReadAllBytes(src);
        int rate = (d[4] << 8) | d[5];
        int n = d.Length - 6, pad = n & 1;  // RIFF chunks are word-aligned
        using (var w = new BinaryWriter(File.Create(dst)))
        {
            w.Write(Encoding.ASCII.GetBytes("RIFF")); w.Write(36 + n + pad); w.Write(Encoding.ASCII.GetBytes("WAVEfmt "));
            w.Write(16); w.Write((short)1); w.Write((short)1); w.Write(rate); w.Write(rate); w.Write((short)1); w.Write((short)8);
            w.Write(Encoding.ASCII.GetBytes("data")); w.Write(n);
            for (int i = 0; i < n; i++) w.Write((byte)(d[6 + i] ^ 0x80));  // signed -> unsigned 8-bit
            if (pad != 0) w.Write((byte)0);
        }
    }

    static void Raw256(string bin, string pal, string dst)
    {
        var d = File.ReadAllBytes(bin); var p = File.ReadAllBytes(pal);
        using (var bmp = new Bitmap(320, 200, PixelFormat.Format24bppRgb))
        {
            for (int y = 0; y < 200; y++)
                for (int x = 0; x < 320; x++)
                {
                    int c = d[y * 320 + x] * 3;
                    bmp.SetPixel(x, y, Color.FromArgb(p[c] * 255 / 63, p[c + 1] * 255 / 63, p[c + 2] * 255 / 63));
                }
            bmp.Save(dst, ImageFormat.Png);
        }
    }

    // Dialogue .DAT: pull out ":<code><text>&<anim>" records in file order.
    static string Dialogue(byte[] d)
    {
        var sb = new StringBuilder();
        for (int i = 0; i < d.Length; i++)
        {
            if (d[i] != ':' || i + 2 >= d.Length) continue;
            int j = i + 2; while (j < d.Length && d[j] >= 0x20 && d[j] != '&') j++;
            if (j >= d.Length || d[j] != '&' || j - i < 4) continue;
            int k = j + 1; while (k < d.Length && d[k] > 0x20 && d[k] < 0x7F) k++;
            sb.AppendFormat("@{0:X5} [{1}] {2}   {{{3}}}\n", i, (char)d[i + 1],
                Cp437.GetString(d, i + 2, j - i - 2).Replace("\\", " / "), Encoding.ASCII.GetString(d, j + 1, k - j - 1));
            i = k - 1;
        }
        return sb.ToString();
    }

    static void Main(string[] args)
    {
        string root = args[0], outRoot = args[1];
        string mdir = Path.Combine(outRoot, "models"), sdir = Path.Combine(outRoot, "sounds"),
               idir = Path.Combine(outRoot, "images"), tdir = Path.Combine(outRoot, "text");
        foreach (var x in new[] { mdir, sdir, idir, tdir }) Directory.CreateDirectory(x);

        // models: loose .3D in archives + STL libraries
        var all = new List<Model>();
        var seen = new HashSet<string>();
        foreach (var f in Directory.GetFiles(root, "*.3D", SearchOption.AllDirectories).OrderBy(s => s))
        {
            var m = Model.Load(f);
            string lib = new DirectoryInfo(Path.GetDirectoryName(f)).Name;
            if (lib.StartsWith("FIGUR")) m.Name = lib + "_" + m.Name;
            if (!seen.Add(m.Name)) continue;
            WriteObj(m, mdir); all.Add(m);
        }
        WriteMtl(mdir);
        Sheet(all, Path.Combine(outRoot, "models_sheet.png"));
        var info = new StringBuilder();
        foreach (var m in all)
            info.AppendFormat("{0,-18} v={1,3} f={2,3} g={3,2} hdr=[{4}] colors={5}\n", m.Name, m.V.Count, m.F.Count, m.Groups.Count,
                string.Join(",", m.Header.Skip(5)), string.Join(",", m.FColor.Distinct().OrderBy(c => c)));
        File.WriteAllText(Path.Combine(mdir, "_models.txt"), info.ToString());
        Console.WriteLine("models: " + all.Count);

        int ns = 0;
        foreach (var f in Directory.GetFiles(root, "*.SND", SearchOption.AllDirectories))
        { Wav(f, Path.Combine(sdir, Path.GetFileNameWithoutExtension(f) + ".wav")); ns++; }
        Console.WriteLine("sounds: " + ns);

        Raw256(Path.Combine(root, "EMPIRE", "PERFD256.BIN"), Path.Combine(root, "EMPIRE", "PERFD256.PAL"), Path.Combine(idir, "PERFD256.png"));

        foreach (var f in Directory.GetFiles(root, "*.*", SearchOption.AllDirectories))
        {
            string ext = Path.GetExtension(f).ToUpper(), n = Path.GetFileName(f);
            string rel = new DirectoryInfo(Path.GetDirectoryName(f)).Name + "_" + n;
            if (ext == ".PGM" || ext == ".HLP" || ext == ".RXY" || ext == ".PAL" && n.StartsWith("PERFD16"))
                File.WriteAllText(Path.Combine(tdir, rel + ".txt"), Cp437.GetString(File.ReadAllBytes(f)).TrimEnd('\x1A'));
            else if (ext == ".DAT")
                File.WriteAllText(Path.Combine(tdir, rel + ".txt"), Dialogue(File.ReadAllBytes(f)));
        }
        Console.WriteLine("text done");
    }
}
