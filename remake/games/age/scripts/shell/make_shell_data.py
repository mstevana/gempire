"""Copies what the AGE presentation shell needs (cockpit / HUD, documentation computer, intro) from the
reverse-engineering export and the original files into games/age/data/shell/ (+ music/, sounds/intro/).

Reproducible: run it again after `reveng age/tools/export_age.py` (or a decoder fix):
    python games/age/scripts/shell/make_shell_data.py

Reads (never writes) `../reveng age/export/` (images, palettes, docs_computer, sounds, music, text),
`../reveng age/extracted/` (the ANI / DEC / RXY files, for the per-layer frame rate and the intro animations)
and `../original age/*.IMD` (the Tomahawk logo videos, copied unchanged: the remake decodes them itself).
Writes:
    games/age/data/shell/shell.json     palettes (6-bit) of every screen, sheet rect tables, the HUD layout
                                        (1OMPTEUR strips, HELP.RXY rects, buttons, gauges), the docs computer
                                        scenes (DEC planes, ANI layers with fps) and the intro animations
    games/age/data/shell/<NAME>.idx     raw 8-bit colour indices, 320x200 (HUD, docs, intro and interlude pictures)
    games/age/data/shell/video/<NAME>.IMD + <NAME>.clt6   the five logo videos and their palettes
    games/age/data/music/AGE.wav, EMPIRE2.wav             the intro songs (OPL renders of the MDY files)
    games/age/data/sounds/intro/*.wav                     the intro samples
The texts (docs pages, intro menu lines) stay in their export files (docs_computer/pages_<L>.json, copied by
install_age_data.py; text/intro_menu.json is copied here).
"""
import json
import os
import shutil
import struct
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
REMAKE = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
ROOT = os.path.dirname(REMAKE)
EXPORT = os.path.join(ROOT, "reveng age", "export")
EXTRACTED = os.path.join(ROOT, "reveng age", "extracted")
ORIGINAL = os.path.join(ROOT, "original age")
DATA = os.path.join(REMAKE, "games", "age", "data")
OUT = os.path.join(DATA, "shell")

sys.path.insert(0, os.path.join(ROOT, "reveng ge", "tools"))
import ani2png  # noqa: E402  (GE parser, parses every AGE ANI / DEC unchanged)

# pictures as 320x200 index files: export image key -> idx name
SHEETS = {
    "INTRO/2OMPTEUR": "2OMPTEUR", "EMPIRE/2OM": "2OM", "INTRO/2OMODO": "2OMODO",
    "DOCS/2CRANDOC": "2CRANDOC", "DOCS/2ORMEC": "2ORMEC", "DOCS/2ORMEC2": "2ORMEC2",
    "DOCS/2SYSTEME": "2SYSTEME", "DOCS/2CARTES": "2CARTES",
    "INTRO/2DEMO": "2DEMO", "INTRO/2FOND1": "2FOND1", "INTRO/2FOND2": "2FOND2", "INTRO/2OGTOM": "2OGTOM",
    "INTRO/2PLANET": "2PLANET", "INTRO/2SCROLL": "2SCROLL", "INTRO/2TITRE": "2TITRE", "INTRO/2TITRE1": "2TITRE1",
    "INTRO/2VAISSO": "2VAISSO",
    # the M2_09 fortress interlude (0357:000D): the 1BIT01 backdrop / sprite sheet in palette 2BIT01.CLT
    "WORLD/2BIT01": "2BIT01",
}
PALETTES = ["2OMPTEUR.CLT", "2OMODO.CLT", "2DEMO.CLT", "2FOND1.CLT", "2FOND2.CLT", "2OGTOM.CLT", "2PLANET.CLT",
            "2SCROLL.CLT", "2TITRE.CLT", "2TITRE1.CLT", "2VAISSO.CLT", "JOUR_1.CLT", "2BIT01.CLT"]
VIDEOS = ["DIO", "DISK", "CLA", "PUCE", "TOM"]


def indices(png_path):
    im = Image.open(png_path)
    assert im.mode == "P", png_path
    assert im.size == (320, 200), png_path
    return im.tobytes()


def pal6(raw):
    assert len(raw) >= 768
    return [[raw[i * 3] & 0x3F, raw[i * 3 + 1] & 0x3F, raw[i * 3 + 2] & 0x3F] for i in range(256)]


def read_rxy(path):
    """RXY: u16 count, then (l, r, t, b) s16 records; read by file size (counts are sometimes short)."""
    d = open(path, "rb").read()
    n = (len(d) - 2) // 8
    return [list(struct.unpack_from("<4h", d, 2 + i * 8)) for i in range(n)]


def sheet_of(lbm):
    """'1TITRE.LBM' -> idx sheet '2TITRE' (the VGA name swap: first letter -> '2', IMS), rxy '1TITRE.RXY'."""
    base = lbm[:-4] if "." in lbm else lbm
    if base == "JPLANET":
        return "2PLANET", None
    return "2" + base[1:], base + ".RXY"


def ani(path):
    raw = ani2png.parse_ani(open(path, "rb").read())
    layers = []
    for L in raw["layers"]:
        layers.append({
            "name": L["name"], "posX": L["posX"], "posY": L["posY"], "deltaX": L["deltaX"], "deltaY": L["deltaY"],
            "transparent": L["transparent"],
            "fps": L["unk1A"],   # ANI layer word +0x1A (0357:0B1E: period = 1000 / fps ms)
            # absolute piece positions (posX + dx, posY + dy) as [pict, rect, x, y]
            "frames": [[[p["pict"], p["rect"], L["posX"] + p["x"], L["posY"] + p["y"]] for p in fr] for fr in L["frames"]],
        })
    return {"pictures": raw["pictures"], "layers": layers}


def dec(path):
    raw = ani2png.parse_dec(open(path, "rb").read())
    return {"pictures": raw["pictures"], "layers": [
        {"name": L["name"], "planes": [[p["pict"], p["rect"], p["order"], p["x"], p["y"], p["transparent"]]
                                       for p in L["planes"]]} for L in raw["layers"]]}


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(os.path.join(OUT, "video"), exist_ok=True)
    images = json.load(open(os.path.join(EXPORT, "images", "images.json")))["images"]
    palettes = json.load(open(os.path.join(EXPORT, "palettes", "palettes.json")))["palettes"]
    out = {"game": "age", "format": "age-shell-1",
           "source": "reveng age/export (images, palettes, docs_computer) + extracted ANI/DEC/RXY + original IMD",
           "palettes": {}, "sheets": {}}
    for clt in PALETTES:
        out["palettes"][clt[:-4]] = pal6(bytes.fromhex(palettes[clt]["raw_hex"]))
    for key, name in SHEETS.items():
        img = images[key]
        with open(os.path.join(OUT, name + ".idx"), "wb") as f:
            f.write(indices(os.path.join(EXPORT, "images", img["png"])))
        out["sheets"][name] = {"palette": img["palette"][:-4], "rects_lrtb": img.get("rects_lrtb", [])}

    # ---------------------------------------------------------------- HUD (EMPIRE: 1OMPTEUR strips, HELP.RXY)
    screens = json.load(open(os.path.join(EXPORT, "docs_computer", "screens.json")))
    strips = read_rxy(os.path.join(EXTRACTED, "INTRO", "1OMPTEUR.RXY"))
    out["hud"] = {
        "note": "Screen layout 320x200: the 1OMPTEUR top strip (sheet rows 0..30) at row 0, the 3D view rows 31..119 "
                "(EMPIRE's 320x90 view, HELP.RXY 13 = 0..318 x 30..119), the panel (sheet rows 32..111) at row 120. "
                "Rects are [l, r, t, b] inclusive, screen pixels.",
        "strip_rects_lrtb": strips,           # [[0,319,0,30],[0,319,32,111]]
        "strip_at": [0, 120],
        "view_lrtb": [0, 319, 31, 119],
        "help_rects_lrtb": screens["help_rects_lrtb"],
        # gameplay_ge_age.md §3.1 / §7.3 (0A2D:00E8 meters, 07B9:13CA keys)
        "bars": {"heat": [84, 123, 3, 7], "oxygen": [168, 207, 4, 5], "survival": [96, 311, 12, 14],
                 "combat": [232, 311, 4, 5], "screen": [196, 203, 171, 190], "power": [208, 213, 172, 190]},
        "message_lrtb": [16, 303, 21, 29],
        "compass_lrtb": [2, 62, 1, 13],
        "radar_at": [16, 137], "radar_size": [52, 51], "radar_centre": [27, 25],
        "selector_lrtb": [232, 302, 135, 181],
        "info_lrtb": [220, 318, 186, 199],
        "preselected_lrtb": [[118, 146, 126, 153], [162, 190, 126, 152]],
        "buttons": {"missile": [122, 139, 162, 177], "outside": [122, 140, 180, 197], "docs": [147, 163, 182, 196],
                    "inventory": [147, 163, 163, 177], "communication": [171, 187, 182, 196],
                    "screen_up": [193, 204, 163, 169], "screen_down": [193, 204, 191, 197],
                    "power_down": [207, 217, 163, 169], "power_up": [207, 217, 191, 197],
                    "empty": [204, 217, 133, 147], "throw": [204, 217, 147, 159], "radar": [16, 69, 136, 188],
                    "menu": [171, 188, 162, 177], "selector": [232, 302, 135, 181]},
    }

    # ---------------------------------------------------------------- docs computer (0C52)
    docs = {"note": "0C52:3179..3237: ECRANDOC (320x90) at screen row 31, the mouse confined to 0..319 x 31..119; "
                    "menu button 132..153 x 105..117 (0C52:0372), exit arrow 156..180 x 105..117 (0C52:3276); the "
                    "pop-up menu box at x 160 centred on row 110 (0C52:03C7..03F9), lines 8 px, text colour 15 on "
                    "colour 4 with a 7 / 6 bevel (0C52:00DF..0277); palette 2OMPTEUR.CLT (0C52:3118)",
            "frame_row": 31, "menu_button_lrtb": [132, 153, 105, 117], "exit_button_lrtb": [156, 180, 105, 117],
            "menu_at": [160, 110], "scenes": {}}
    for name in ["FORMEC", "ARMES", "2SYSTEME", "2CARTES"]:
        a = ani(os.path.join(EXTRACTED, "DOCS", name + ".ANI"))
        d = dec(os.path.join(EXTRACTED, "DOCS", name + ".DEC"))
        sheets = {}
        for slot, pic in enumerate(a["pictures"]):
            if slot == 0 or not pic:
                continue
            sh, rxy = sheet_of(pic)
            if sh not in out["sheets"]:
                continue
            sheets[str(slot)] = sh
            if rxy and os.path.exists(os.path.join(EXTRACTED, "DOCS", rxy)):
                out["sheets"][sh]["rects_lrtb"] = read_rxy(os.path.join(EXTRACTED, "DOCS", rxy))
        docs["scenes"][name] = {"sheets": sheets, "ani": a["layers"], "dec": d["layers"]}
    out["docs"] = docs

    # ---------------------------------------------------------------- intro (INTRO.EXE 05FF:0719)
    intro = {"note": "INTRO 05FF:0719: logo videos DIO DISK CLA PUCE TOM (EMPIRE2 music), white fade + EXPLO, "
                     "2OGTOM + COME ~5 s; JSCROLL over 2FOND2 (FUSEE loop), JVAISSO over 2FOND1, 2TITRE over "
                     "2PLANET at 1000/14 ms (AGE music); cockpit menu on 2OMODO with the 1OMPTEUR strips "
                     "(05FF:2A61)", "anims": {}, "videos": VIDEOS}
    for name in ["JSCROLL", "JVAISSO", "2TITRE"]:
        a = ani(os.path.join(EXTRACTED, "INTRO", name + ".ANI"))
        sheets = {}
        for slot, pic in enumerate(a["pictures"]):
            if not pic:
                continue
            sh, rxy = sheet_of(pic)
            sheets[str(slot)] = sh
            if rxy and os.path.exists(os.path.join(EXTRACTED, "INTRO", rxy)):
                out["sheets"].setdefault(sh, {"palette": sh, "rects_lrtb": []})
                out["sheets"][sh]["rects_lrtb"] = read_rxy(os.path.join(EXTRACTED, "INTRO", rxy))
        intro["anims"][name] = {"sheets": sheets, "layers": a["layers"]}
    out["intro"] = intro
    out["intro_menu"] = json.load(open(os.path.join(EXPORT, "text", "intro_menu.json"), encoding="utf8"))["lines"]

    # videos: the IMD files unchanged + their CLT (bits 6-7 masked as the player does, 0578:00AC)
    for v in VIDEOS:
        shutil.copyfile(os.path.join(ORIGINAL, v + ".IMD"), os.path.join(OUT, "video", v + ".IMD"))
        out["palettes"][v] = pal6(bytes.fromhex(palettes[v + ".CLT"]["raw_hex"]))

    json.dump(out, open(os.path.join(OUT, "shell.json"), "w"), separators=(",", ":"))

    # music and intro sounds
    os.makedirs(os.path.join(DATA, "music"), exist_ok=True)
    for s in ["AGE.wav", "EMPIRE2.wav"]:
        shutil.copyfile(os.path.join(EXPORT, "music", s), os.path.join(DATA, "music", s))
    os.makedirs(os.path.join(DATA, "sounds", "intro"), exist_ok=True)
    for s in os.listdir(os.path.join(EXPORT, "sounds", "intro")):
        shutil.copyfile(os.path.join(EXPORT, "sounds", "intro", s), os.path.join(DATA, "sounds", "intro", s))
    print("shell data: %d sheets, %d palettes, %d videos -> %s" % (len(out["sheets"]), len(out["palettes"]),
                                                                   len(VIDEOS), OUT))


if __name__ == "__main__":
    main()
