#!/usr/bin/env python3
"""
Advanced Galactic Empire (Coktel Vision, 1991) - DIALOG?.DAG exporter.

DIALOG{L}.DAG holds every spoken "communication" text of the game, one file per
language (A = English, B = French, C = Italian, D = Spanish, E = German; the
letter comes from the table DS:00C4 "BEADC" indexed by the LG_xx switch,
see docs/dialogue_age.md).

File layout (read by EMPIRE.EXE segment 0306):
    u16  N                                   0306:0111 (read 2 bytes -> [1836])
    N x { u16 id, u16 len, u32 offset }      0306:0157 (index -> [1858])
    text blocks: lines separated by 0x0D, block ends with 0x00 ('len'
    includes the NUL); a '#' byte separates blocks and is never read.

The engine seeks to 'offset' (0306:0005) and reads one line at a time (100-byte
buffer, 0306:0064); 'len' is unused by the engine.

Output: assets/dialogue/DIALOG{L}.json  (+ DIALOG{L}.txt plain dump)

The 'referenced_by' field is a heuristic cross-reference: the level scripts
(extracted/WORLD/M?_??.DAT) queue a DAG record with script opcode 0x3F
("SAY id:u16 radius:u16", 1631:23DC); every byte pattern 3F <id lo> <id hi>
found in a level DAT is reported with the radius that follows it.

Usage:  python tools/dag.py            (all five languages)
        python tools/dag.py A          (one language)
"""
import glob
import json
import os
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = os.path.join(os.path.dirname(ROOT), "original age")
WORLD = os.path.join(ROOT, "extracted", "WORLD")
OUT = os.path.join(ROOT, "assets", "dialogue")

LANG = {"A": "English", "B": "French", "C": "Italian", "D": "Spanish", "E": "German"}

# Speaker marker glyph pairs of EMPIRE8.LET (custom glyphs in the CP437 box range)
SPEAKERS = {
    (0xAE, 0xAF): "npc",            # << >>  a Being speaking (outside message)
    (0xC8, 0xC7): "computer",       # robot-face glyphs: the vessel's biocomputer "Control"
    (0xCB, 0xCC): "computer_alert", # robot face with open mouth: warnings
}
GLYPHS = {0xC7: "{robot}", 0xC8: "{robot}", 0xCB: "{alert}", 0xCC: "{alert}",
          0xC9: "°", 0xAE: "«", 0xAF: "»", 0xF8: "°"}


def decode(b):
    out = []
    for c in b:
        if c in GLYPHS:
            out.append(GLYPHS[c])
        else:
            out.append(bytes([c]).decode("cp437"))
    return "".join(out)


def parse_line(raw):
    """Split a line into speaker + text (markers stripped)."""
    body = raw.rstrip(b" ")
    speaker = None
    if len(body) >= 1:
        for (o, c), name in SPEAKERS.items():
            if body[0] == o:
                speaker = name
                body = body[1:]
                if body.endswith(bytes([c])):
                    body = body[:-1]
                break
    # 2-line form used in 2D scenes: "...>\<..." (backslash = line break,
    # only honoured by the 2D-scene message box, 0FA4:0A41)
    parts = []
    for seg in body.split(b"\\"):
        seg = seg.strip(b" ")
        for (o, c) in SPEAKERS:
            if seg[:1] == bytes([o]):
                seg = seg[1:]
            if seg[-1:] == bytes([c]):
                seg = seg[:-1]
        parts.append(decode(seg).strip())
    return {
        "speaker": speaker,
        "text": " ".join(parts),
        "display_lines": parts,
        "raw": decode(raw),
    }


def scan_levels(ids):
    refs = {i: [] for i in ids}
    for f in sorted(glob.glob(os.path.join(WORLD, "M?_??.DAT"))):
        data = open(f, "rb").read()
        name = os.path.splitext(os.path.basename(f))[0]
        for i in ids:
            pat = b"\x3f" + struct.pack("<H", i)
            p = data.find(pat)
            while p >= 0:
                radius = struct.unpack_from("<H", data, p + 3)[0] if p + 5 <= len(data) else None
                refs[i].append({"level": name, "file_offset": p, "radius": radius})
                p = data.find(pat, p + 1)
    return refs


def parse(path):
    data = open(path, "rb").read()
    n = struct.unpack_from("<H", data, 0)[0]
    recs = []
    for k in range(n):
        rid, ln, off = struct.unpack_from("<HHI", data, 2 + 8 * k)
        block = data[off:off + ln]
        assert block.endswith(b"\0"), (path, rid)
        lines = block[:-1].split(b"\r")
        recs.append({
            "index": k, "id": rid, "offset": off, "length": ln,
            "separator_ok": off + ln >= len(data) or data[off + ln] == 0x23,
            "lines": [parse_line(l) for l in lines],
        })
    return n, recs


def main():
    langs = sys.argv[1:] or list(LANG)
    os.makedirs(OUT, exist_ok=True)
    refs = None
    for L in langs:
        path = os.path.join(GAME, "DIALOG%s.DAG" % L)
        n, recs = parse(path)
        if refs is None:
            refs = scan_levels([r["id"] for r in recs])
        for r in recs:
            r["referenced_by"] = refs.get(r["id"], [])
        doc = {
            "file": os.path.basename(path),
            "language": LANG[L],
            "count": n,
            "format": {
                "header": "u16 count, then count x {u16 id, u16 len, u32 offset}",
                "block": "lines separated by 0x0D, terminated by 0x00 (len includes NUL); '#' separator after each block",
                "speaker_markers": {"0xAE..0xAF": "npc", "0xC8..0xC7": "computer", "0xCB..0xCC": "computer_alert"},
                "line_break": "'\\\\' splits a line in two (2D-scene message box only)",
            },
            "engine": {
                "queue_opcode": "PGM opcode 0x3F: SAY u16 id, u16 radius (1631:23DC)",
                "queue_size": 10,
                "line_time_ms": "3000 (+2000 if strlen > 48, +3000 in 2D scenes, -2000 on planet 3)",
                "cancel": "message dropped when |dx|+|dz| from the enqueue position exceeds radius (0FA4:1021)",
                "skip": "Communication key/button (F6) shows the next line at once (07B9:0096)",
            },
            "records": recs,
        }
        with open(os.path.join(OUT, "DIALOG%s.json" % L), "w", encoding="utf-8") as fp:
            json.dump(doc, fp, ensure_ascii=False, indent=1)
        with open(os.path.join(OUT, "DIALOG%s.txt" % L), "w", encoding="utf-8") as fp:
            for r in recs:
                where = ", ".join("%s r=%s" % (x["level"], x["radius"]) for x in r["referenced_by"]) or "unreferenced"
                fp.write("[%d] (%s)\n" % (r["id"], where))
                for ln in r["lines"]:
                    fp.write("  %-14s %s\n" % (ln["speaker"] or "-", " / ".join(ln["display_lines"])))
        print("DIALOG%s.DAG: %d records -> assets/dialogue/DIALOG%s.json" % (L, n, L))


if __name__ == "__main__":
    main()
