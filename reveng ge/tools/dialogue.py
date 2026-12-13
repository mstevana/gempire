#!/usr/bin/env python3
"""
Galactic Empire (Coktel Vision, 1990) - conversation data exporter.

Parses extracted/EMPIRE/DLG{n}{v}.DAT (and, for cross-reference, the NPC /
item / string tables of MONDE{n}{v}.DAT) and writes an engine-agnostic JSON
description to assets/dialogue/DLG{n}{v}.json.

See docs/dialogue_system.md for the format, the reconstructed algorithm and the
code addresses (EMPIRE.EXE segment 17E4) this is based on.

Usage:  python tools/dialogue.py            (all DLG files)
        python tools/dialogue.py DLG1B      (one file)
"""
import json
import os
import struct
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "extracted", "EMPIRE")
OUT = os.path.join(ROOT, "assets", "dialogue")

ENC = "cp437"

# ---------------------------------------------------------------- constants --

# Mood-pad / 3x3 emotion grid.  cell = col + 3*row
#   col = band(P)  (fear,       entity byte +0x29)
#   row = band(A)  (aggression, entity byte +0x21)
#   band(v) = (v*64//10)//22  -> 0 for 0..3, 1 for 4..6, 2 for 7..10
CELL_NAMES = {
    0: "friendly",   # low A, low P   (smiling mask, top-left)
    1: "reserved",   # low A, mid P
    2: "timid",      # low A, high P  (worried mask, top-right)
    3: "casual",     # mid A, low P
    4: "neutral",    # mid A, mid P   (neutral mask, centre)
    5: "wary",       # mid A, high P
    6: "cheeky",     # high A, low P  (grinning mask, bottom-left)
    7: "rude",       # high A, mid P
    8: "hostile",    # high A, high P (angry mask, bottom-right)
}
PLAYER_BUTTONS = [0, 2, 4, 6, 8]          # only these 5 masks are clickable
# mood-delta table column order (17E4:284F): pad button -> column
BUTTON_TO_ACTION = {0: 0, 2: 1, 4: 2, 6: 3, 8: 4}
# mood quadrant index used by the delta table (17E4:2884)
QUADRANTS = {
    0: "A<6,P<6",
    1: "A>=6,P>=6",
    2: "A<6,P>=6",
    3: "A>=6,P<6",
}

# '*NN' command semantics (17E4:0A21 dispatcher, table at 17E4:0F0D/0F23)
COMMANDS = {
    0: "trade_offer_text",      # display only: "%s"=random player item, "%s"=NPC item (17E4:0147)
    1: "trade_accept",          # swap NPC item <-> chosen player item, goto
    2: "goto",                  # plain goto (display also substitutes NPC item name)
    3: "yes_no",                # O/N box: yes -> target1, no -> target2
    4: "subst_player_alias",    # display only: %s = player alias
    5: "subst_npc_title",       # display only: %s = NPC title string
    6: "if_player_has_no_items_goto",
    7: "threat_check",          # P > 6 -> target1 (fights back) else target2 (submits)
    8: "npc_gives_item",        # NPC's item -> player, then goto
    9: "if_npc_has_no_item_goto",
    10: "adjust_mood",          # A += d1, P += d2 (clamped 0..10)
    11: "confiscate_weapons_and_give_item",
    98: "farewell_by_mood_trend",
    99: "end_conversation",
}

# *98: sign(A_now - A_start), sign(P_now - P_start) -> farewell scene (17E4:0E2F, table 0EFB)
#      index = 3*sA + sP, s = 0 (decreased) / 1 (same) / 2 (increased)
FAREWELL_TABLE = {0: 91, 1: 97, 2: 95, 3: 98, 4: 93, 5: 94, 6: 92, 7: 96, 8: 90}

# face animation letters (17E4:19DA, table 17E4:1AD4): rotation of the head mesh
FACE_OPS = {
    "A": {"axis": "y", "deg_per_step": 3},   # yaw   (shake head)
    "a": {"axis": "y", "deg_per_step": -3},
    "B": {"axis": "z", "deg_per_step": 3},   # roll  (tilt about the forward axis; asm-confirmed 2026-10-02)
    "b": {"axis": "z", "deg_per_step": -3},
    "C": {"axis": "x", "deg_per_step": 3},   # pitch (nod)
    "c": {"axis": "x", "deg_per_step": -3},
}

# head model per NPC type (17E4:1AEC, jump table 17E4:1D1C, suffixes at DS:0923)
HEAD_SUFFIX = {1: "D", 2: "C", 3: "B", 4: "J", 5: "K", 6: "L", 7: "M",
               8: "", 9: "L", 10: "M", 11: "K", 12: "L", 13: "M"}


def head_models(npc_type):
    s = HEAD_SUFFIX.get(npc_type, "")
    lib = "FIGUR%s.STL" % s
    return {
        "library": lib,
        "morph_targets": {  # bilinear morph by (P, A), 17E4:0F39
            "A_low_P_low": "FIGUR%s1.3D" % s,
            "A_low_P_high": "FIGUR%s2.3D" % s,
            "A_high_P_low": "FIGUR%s3.3D" % s,
            "A_high_P_high": "FIGUR%s4.3D" % s,
        },
        "eye": "OEI.3D", "mouth": "BOUCHE.3D",
    }


def s8(b):
    return b - 256 if b > 127 else b


# ------------------------------------------------------------- DLG parsing --

def parse_dlg(data):
    n = struct.unpack_from("<H", data, 0)[0]
    counts = list(data[2:2 + n])
    groups = []
    for g in range(n):
        tl = [s8(x) for x in data[2 + n + 10 * g: 2 + n + 10 * g + 10]]
        groups.append(tl[:counts[g]])
    base = 2 + 11 * n
    moods = []
    for g in range(n):
        t = [s8(x) for x in data[base + 40 * g: base + 40 * g + 40]]
        # t[(action*4 + quadrant)*2 + {0:dA, 1:dP}]
        tbl = {}
        for btn, act in BUTTON_TO_ACTION.items():
            row = {}
            for q in range(4):
                i = (act * 4 + q) * 2
                row[QUADRANTS[q]] = {"dA": t[i], "dP": t[i + 1]}
            tbl[str(btn)] = row
        moods.append(tbl)
    p = 2 + 51 * n
    records = []
    while True:
        keys = []
        while True:
            k = [s8(x) for x in data[p:p + 4]]
            m = data[p + 4]
            p += 5
            if m == 0x23:          # '#': end of table
                break
            keys.append(k)
            if m != 0x21:          # '!': another key for the same text
                break
        if m == 0x23:
            break
        if m != 0x3A:
            raise ValueError("bad marker %02x at %x" % (m, p - 1))
        ln = data[p]
        off = p - 1
        raw = data[p + 1:p + 1 + ln].split(b"\0")[0]
        p += ln + 1
        records.append({"offset": off, "keys": keys, "raw": raw.decode(ENC)})
    return {"n_groups": n, "groups": groups, "moods": moods, "records": records,
            "end_offset": p}


def parse_goto(s, i):
    """3 digits at s[i:i+3] -> (scene, step)"""
    try:
        return {"scene": int(s[i:i + 2]), "step": int(s[i + 2])}
    except (ValueError, IndexError):
        return None


def parse_command(raw):
    """First '*' or '$' anywhere in the record (17E4:0842)."""
    idx = [i for i in (raw.find("*"), raw.find("$")) if i >= 0]
    if not idx:
        return None
    i = min(idx)
    s = raw[i:]
    if s[0] == "$":
        return {"op": "goto", "code": "$" + s[1:4], "target": parse_goto(s, 1)}
    try:
        nn = int(s[1:3])
    except ValueError:
        return {"op": "unknown", "code": s}
    cmd = {"op": COMMANDS.get(nn, "none(%02d)" % nn), "nn": nn, "code": s}
    if nn in (1, 2, 6, 8, 9):
        cmd["target"] = parse_goto(s, 4)
    elif nn in (3, 7):
        cmd["target"] = parse_goto(s, 4)
        cmd["target2"] = parse_goto(s, 8)
    elif nn == 10:
        # engine reads A delta as sign s[4], digits s[5:7]; P delta as sign s[7],
        # digits s[8:10] -> off by one: s[7] is ',' and s[8] is the sign char.
        def dig(c):
            return ord(c) - 0x30
        try:
            da = dig(s[5]) * 10 + dig(s[6])
            if s[4] == "-":
                da = -da
            dp_intended = int(s[9:11]) * (-1 if s[8] == "-" else 1)
            dp_bug = dig(s[8]) * 10 + dig(s[9])
            if s[7] == "-":
                dp_bug = -dp_bug
            cmd.update({"dA": da, "dP": dp_intended, "dP_original_exe": dp_bug})
        except (IndexError, ValueError):
            pass
    if nn in (0, 2, 4, 5):
        cmd["substitution"] = {0: ["player_item_name", "npc_item_name"],
                               2: ["npc_item_name"],
                               4: ["player_alias"],
                               5: ["npc_title"]}[nn]
    return cmd


def parse_face(raw):
    """Pairs after '&' up to '*'/'$' (17E4:0007)."""
    i = raw.find("&")
    if i < 0:
        return None, []
    s = raw[i:]
    for stop in "*$":
        j = s.find(stop)
        if j >= 0:
            s = s[:j]
    seq = []
    k = 1
    while k < len(s):
        c = s[k]
        if c in FACE_OPS and k + 1 < len(s):
            seq.append({"op": c, "axis": FACE_OPS[c]["axis"],
                        "steps": ord(s[k + 1]) - 0x30,
                        "deg_per_step": FACE_OPS[c]["deg_per_step"]})
        k += 2
    return s[1:], seq


def display_text(raw):
    """Text shown on screen: up to first '$', '*' or '&' (17E4:04C0)."""
    cut = len(raw)
    for c in "$*&":
        j = raw.find(c)
        if j >= 0:
            cut = min(cut, j)
    t = raw[:cut]
    return t, t.split("\\")


# ------------------------------------------------------------ MONDE parsing --

def parse_monde(path):
    """Minimal cross-reference: dialogue NPC table, item table, string table.
    Full MONDE decoding is done elsewhere; only fields used by dialogue here."""
    if not os.path.exists(path):
        return None
    d = open(path, "rb").read()
    w = lambda o: struct.unpack_from("<H", d, o)[0]
    p = 0x70 + 2 + 0x64
    n = w(p); p += 2 + 2 * n
    n = w(p); p += 2 + 2 * n
    ndlg = w(p); p += 2
    # the EXEs use 46-byte records (B/E data); A/C/D data has 45-byte records
    rs = 46
    if not all(d[p + i * 46 + 44] == 0 and d[p + i * 46 + 45] == 0 for i in range(ndlg)):
        rs = 45
    ents = []
    for i in range(ndlg):
        r = d[p + i * rs: p + i * rs + rs]
        ents.append({
            "index": i,
            "object": struct.unpack_from("<H", r, 0)[0],
            "npc_type": r[3],
            "title_string": r[4],
            "A_aggression": r[0x21],
            "P_fear": r[0x29],
            "talk_count": r[0x28],
            "item": r[0x2B],
            "raw_unknown": {"+02": r[2], "+05": r[5], "+06": r[6], "+22": r[0x22],
                            "+23": r[0x23], "+24": r[0x24], "+25": r[0x25],
                            "+26": r[0x26], "+27": r[0x27], "+2a": r[0x2A]},
        })
    p += ndlg * rs
    n4 = w(p); p += 2 + 4 * n4
    nstr = w(p); p += 2
    nsnd = w(p); p += 2
    nitems = w(p); p += 2
    items = []
    if rs == 46:
        for i in range(nitems):
            r = d[p + 14 * i: p + 14 * i + 14]
            items.append({"index": i, "holder": w(p + 14 * i), "name_string": r[4],
                          "subtype": r[8], "cost": r[0xA], "in_inventory": r[0xB]})
    parts = d.split(b"\0")
    strings = [x.decode(ENC) for x in parts[-(nstr + nsnd + 1):-1]][:nstr]
    if len(strings) != nstr:
        strings = []

    def sname(i):
        return strings[i] if 0 <= i < len(strings) else None
    for e in ents:
        e["title"] = sname(e["title_string"])
        if e["item"] != 0x63 and e["item"] < len(items):
            e["item_name"] = sname(items[e["item"]]["name_string"])
        elif e["item"] == 0x63:
            e["item"] = None
        e["refuses_to_talk"] = e["A_aggression"] >= 10 or e["P_fear"] >= 10
    for it in items:
        it["name"] = sname(it["name_string"])
    return {"record_size": rs, "npcs": ents, "items": items,
            "strings": {"refuse": sname(21), "no_target": sname(43),
                        "out_of_range": sname(44)}}


# ------------------------------------------------------------------ export --

def build(name):
    n, v = int(name[3]), name[4]
    data = open(os.path.join(SRC, name + ".DAT"), "rb").read()
    dlg = parse_dlg(data)

    recs = []
    scenes = {}
    for rid, r in enumerate(dlg["records"]):
        raw = r["raw"]
        text, lines = display_text(raw)
        anim_raw, anim = parse_face(raw)
        cmd = parse_command(raw)
        steps = sorted({k[3] for k in r["keys"]})
        rec = {
            "id": rid,
            "offset": r["offset"],
            "keys": [{"scene": k[0], "cell": k[1], "npc_type": k[2], "step": k[3]}
                     for k in r["keys"]],
            "speaker": "npc" if steps and steps[0] % 2 else "player",
            "text": text,
            "lines": lines,
            "raw": raw,
            "face_anim_raw": anim_raw,
            "face_anim": anim,
            "command": cmd,
        }
        recs.append(rec)
        for k in r["keys"]:
            sc = scenes.setdefault(str(k[0]), {})
            st = sc.setdefault(str(k[3]), {
                "speaker": "npc" if k[3] % 2 else "player",
                "cell_source": "npc_mood_cell" if k[3] % 2 else "player_button",
                "variants": []})
            st["variants"].append({
                "npc_type": None if k[2] == -1 else k[2],
                "cell": "any" if k[1] == 9 else k[1],
                "record": rid})

    npc_types = sorted({k[2] for r in dlg["records"] for k in r["keys"] if k[2] >= 0}
                       | {t for g in dlg["groups"] for t in g})
    out = {
        "source": name + ".DAT",
        "planet": n,
        "data_version": v,
        "language": "de" if v == "E" else "fr",
        "text_encoding_in_file": ENC,
        "player_alias": "Marcel Fastoche (version index 0 = 'A') / Ted Fost (other versions)",
        "model": {
            "mood": {
                "A": "aggression, NPC entity byte +0x21, 0..10",
                "P": "fear, NPC entity byte +0x29, 0..10",
                "band": "band(v) = (v*64//10)//22 -> 0:0-3, 1:4-6, 2:7-10",
                "npc_cell": "band(P) + 3*band(A)",
                "cell_names": {str(k): v for k, v in CELL_NAMES.items()},
                "clamp": [0, 10],
                "refuse_if": "A == 10 or P == 10 (string 21 'REFUS DE COMMUNICATION')",
                "after_conversation": "if A == 0 then A = 1",
            },
            "player_buttons": {str(b): CELL_NAMES[b] for b in PLAYER_BUTTONS},
            "turns": "even step = player (key cell = clicked button), odd step = NPC (key cell = NPC mood cell)",
            "lookup": "first record in file order with scene==k0, (cell==k1 or k1==9), step==k3, (npc_type==k2 or k2==-1)",
            "missing_record": "step += 1 (no text)",
            "no_command": "step += 1",
            "start_scene": "0 if talk_count == 0 else 1; talk_count += 1",
            "end_text": {"scene": 99, "cell": 9, "step": 8},
            "farewell_table": {str(k): v for k, v in FAREWELL_TABLE.items()},
            "threat_check_threshold_P": 6,
            "sounds": {"0": ["HAHA.SND", 3500], "6": ["HAHA.SND", 5000],
                       "2": ["BLABLA.SND", 4500], "4": ["BLABLA.SND", 7000],
                       "8": ["BLABLA.SND", 5500]},
        },
        "npc_groups": [{"id": g, "npc_types": dlg["groups"][g],
                        "mood_deltas_after_player_line": dlg["moods"][g]}
                       for g in range(dlg["n_groups"])],
        "npc_types": {str(t): {"group": next((g for g in range(dlg["n_groups"])
                                               if t in dlg["groups"][g]), 0),
                               "head": head_models(t)} for t in npc_types},
        "commands": {str(k): v for k, v in COMMANDS.items()},
        "scenes": {k: scenes[k] for k in sorted(scenes, key=int)},
        "records": recs,
    }
    mv = v if v in "BE" else "B"
    m = parse_monde(os.path.join(SRC, "MONDE%d%s.DAT" % (n, mv)))
    if m:
        m["source"] = "MONDE%d%s.DAT" % (n, mv)
        out["world_crossref"] = m
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    names = sys.argv[1:] or sorted(f[:-4] for f in os.listdir(SRC)
                                   if f.startswith("DLG") and f.endswith(".DAT"))
    for name in names:
        out = build(name)
        path = os.path.join(OUT, name + ".json")
        with open(path, "w", encoding="utf-8") as f:
            json.dump(out, f, ensure_ascii=False, indent=1)
        print("%s: %d records, %d scenes -> %s" % (
            name, len(out["records"]), len(out["scenes"]), os.path.relpath(path, ROOT)))


if __name__ == "__main__":
    main()
