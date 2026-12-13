"""Copies what the AGE 2D room scene needs from the reverse-engineering export into games/age/data/rooms/scene/
(a subfolder: games/age/data/rooms/ itself holds the foundation's plain copy of export/rooms/).

Reproducible: run it again after `reveng age/tools/export_age.py rooms` (or after a decoder fix):
    python games/age/rooms/make_room_data.py

Reads (never writes) `../reveng age/export/` (rooms, palettes, images, levels) and the extracted `BMP_6nn.ANI`
files (only for the per-layer frame rate, which the export leaves out). Writes:
    games/age/data/rooms/scene/room_scenes.json   every 2D level: view height, 6-bit palette, viewport, hotspots,
                                             ANI sheets (rects) and layers (fps, frames of pieces), the click /
                                             entry / label triggers and the instruction list of the level script
                                             (pc, op, mnemonic, args; no text)
    games/age/data/rooms/scene/<NAME>.idx        raw 8-bit colour indices, 320x200 (backdrops and ANI sheets)
    games/age/data/rooms/scene/pointer.json      the original pointer: 13 8x8 frames cut from 2OM (EMPIRE.STK)
The level strings are not copied (the room scene does not show text).
"""
import base64
import json
import os
import struct
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
REMAKE = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
ROOT = os.path.dirname(REMAKE)
EXPORT = os.path.join(ROOT, "reveng age", "export")
EXTRACTED = os.path.join(ROOT, "reveng age", "extracted", "WORLD")
OUT = os.path.join(REMAKE, "games", "age", "data", "rooms", "scene")

sys.path.insert(0, os.path.join(ROOT, "reveng ge", "tools"))
import ani2png  # noqa: E402  (GE parser, parses every AGE ANI unchanged)

# EMPIRE 10C3:06A2..070E: 13 pointer frames, 8x8 surfaces, cut from the 2OM sheet with the 2OM.RXY rects listed at
# DS:048E; 0AD9:075A cycles frames 0..11 every 100 ms (frame 8 while a button is down, 0AD9:08F8); hot spot
# (4, 4) (10C3:081E -> 0BE3:0003).
POINTER_RECTS = [20, 21, 22, 23, 27, 26, 25, 16, 17, 18, 19, 24, 15]


def indices(png_path):
    im = Image.open(png_path)
    assert im.mode == "P", png_path
    assert im.size == (320, 200), png_path
    return im.tobytes()


def pal6(clt_name, palettes):
    raw = bytes.fromhex(palettes[clt_name]["raw_hex"])
    assert len(raw) == 768
    return [[raw[i * 3] & 0x3F, raw[i * 3 + 1] & 0x3F, raw[i * 3 + 2] & 0x3F] for i in range(256)]


def main():
    os.makedirs(OUT, exist_ok=True)
    palettes = json.load(open(os.path.join(EXPORT, "palettes", "palettes.json")))["palettes"]
    index = json.load(open(os.path.join(EXPORT, "rooms", "rooms.json")))["rooms"]
    out_rooms = {}
    written = set()

    def write_idx(name, data):
        if name in written:
            return
        with open(os.path.join(OUT, name + ".idx"), "wb") as f:
            f.write(data)
        written.add(name)

    for level in sorted(index):
        r = json.load(open(os.path.join(EXPORT, "rooms", level + ".json")))
        lv = json.load(open(os.path.join(EXPORT, "levels", level + ".json")))
        room = {
            "level": level,
            "view_height": r["view_height"],
            "palette": r["palette"],
            "palette6": pal6(r["palette"], palettes),
            "backdrop": None,
            "viewport_lrtb": r["viewport_lrtb"],
            "hotspots": [],
            "sheets": {},
            "layers": [],
        }
        assert r["view_height"] == lv["view_height_2d"], level
        if r["backdrop"]:
            name = r["backdrop"][:-4]
            write_idx(name, indices(os.path.join(EXPORT, "rooms", r["backdrop"])))
            room["backdrop"] = name + ".idx"
        for h in r["hotspots"]:
            room["hotspots"].append({k: h[k] for k in ("index", "key", "rect_lrtb", "enabled_at_load", "triggers")})
        anim = r.get("animation")
        if anim:
            for p in anim["pictures"]:
                if not p.get("sheet"):
                    continue
                write_idx(p["sheet"], indices(os.path.join(EXPORT, "rooms", p["png"])))
                room["sheets"][str(p["slot"])] = {"name": p["sheet"], "file": p["sheet"] + ".idx",
                                                  "rects_lrtb": p["rects_lrtb"]}
            raw = ani2png.parse_ani(open(os.path.join(EXTRACTED, anim["file"]), "rb").read())
            assert len(raw["layers"]) == len(anim["layers"]), level
            for L, R in zip(anim["layers"], raw["layers"]):
                assert L["frame_count"] == R["frameCount"] == len(L["frames"]), (level, L["name"])
                frames = []
                for fe, fr in zip(L["frames"], R["frames"]):
                    assert len(fe) == len(fr)
                    for pe, pr in zip(fe, fr):
                        # 04B4:0007: piece at (posX + dx, posY + dy) (posY is stored +31 at load, 0357:0A81, and
                        # the draw subtracts 31 again); the export already holds the sum
                        assert (pe["x"], pe["y"]) == (R["posX"] + pr["x"], R["posY"] + pr["y"]), (level, L["name"])
                    frames.append([[p["pict"], p["rect"], p["x"], p["y"]] for p in fe])
                room["layers"].append({
                    "index": L["index"], "name": L["name"], "transparent": L["transparent"],
                    # ANI layer word +0x1A: frames per second; 0357:0B1E: period = 1000 / fps ms
                    "fps": R["unk1A"],
                    "frames": frames,
                })
        trig = []
        for t in lv["triggers"]:
            if t["event"] in ("action", "label"):
                trig.append({"index": t["index"], "key": t["key"], "event": t["event"], "param": t["param"],
                             "offset": t["script_offset"]})
        room["triggers"] = trig
        room["script"] = [[i["pc"], i["op"], i["mnemonic"], i["args"]] for i in lv["disassembly"]]
        # every hotspot's trigger list is exactly the action triggers with its key
        for h in room["hotspots"]:
            mine = [t["index"] for t in trig if t["event"] == "action" and t["key"] == h["key"]]
            assert mine == h["triggers"], (level, h["index"], mine, h["triggers"])
        out_rooms[level] = room

    # pointer
    om = indices(os.path.join(EXPORT, "images", "EMPIRE", "2OM.png"))
    rects = json.load(open(os.path.join(EXPORT, "images", "images.json")))["images"]["EMPIRE/2OM"]["rects_lrtb"]
    frames = []
    for ri in POINTER_RECTS:
        l, rr, t, b = rects[ri]
        buf = bytearray(64)
        for y in range(t, b + 1):
            for x in range(l, rr + 1):
                if x - l < 8 and y - t < 8:
                    buf[(y - t) * 8 + (x - l)] = om[y * 320 + x]
        frames.append({"rect": ri, "size": [rr - l + 1, b - t + 1], "pixels": base64.b64encode(bytes(buf)).decode()})
    pointer = {
        "source": "2OM.IMS + 2OM.RXY (EMPIRE.STK), rects DS:048E; 8x8 surfaces, colour 0 transparent",
        "hot": [4, 4], "step_ms": 100, "cycle": list(range(12)), "held_frame": 8, "frames": frames,
    }
    json.dump(pointer, open(os.path.join(OUT, "pointer.json"), "w"), indent=1)
    json.dump({"game": "age", "format": "age-rooms-remake-1",
               "source": "reveng age/export/rooms + levels + palettes; layer fps from the extracted BMP_6nn.ANI",
               "rooms": out_rooms}, open(os.path.join(OUT, "room_scenes.json"), "w"), separators=(",", ":"))
    print("rooms: %d, idx files: %d -> %s" % (len(out_rooms), len(written), OUT))


if __name__ == "__main__":
    main()
