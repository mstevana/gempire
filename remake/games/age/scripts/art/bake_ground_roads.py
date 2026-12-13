"""Road masks and acid channel fields of the AGE 3D levels for the remade ground (AGE art pass, 2026-10-03;
acid 2026-10-05):

    python games/age/scripts/art/bake_ground_roads.py

Reads games/age/data/worlds/<LEVEL>.json (the .3DW ground polygons, `polylines` with >= 3 points: the outlines
that carve the collision grid, format_3d.md §4; the tag is the polygon's colour index in the classic look) and
writes, for the polygons that are NOT acid or quicksand (tag != 3, 6),
games/age/data/worlds/ground_roads_<LEVEL>.json = {"texel": 0.5, "origin": [x, z] (Godot metres of texel (0, 0)'s
corner), "w", "h", "style", "data": base64 L8}. The value is a signed distance ramp: 0.5 on the road edge,
1.0 from 2 m inside, 0.0 from 1.5 m outside. AgeEnvArt hands it to GroundDetail as its lane field, so the road
is flat (no relief), free of scatter and carries skid marks, and games/age/shaders/age_ground.gdshader paints
the road surface there. Style per level: filled polygons (city asphalt, fortress concrete slabs, prison and robot
complex floor plates) or, in the desert (M4_00: the polygons do not carve the grid), tracks along their outlines.

Tag 3 polygons are acid channels / pools (every "CAREFUL ACID!" contact zone lies on one; blue in F2): they are
left out of the road mask and baked instead to games/age/data/worlds/ground_acid_<LEVEL>.json = {"texel": 0.5,
"origin", "w", "h", "range": R, "data": base64 L8}: the signed distance to the union of the level's acid polygons,
v = 0.5 + 0.5 * d / R clamped (d in metres, > 0 inside, R = ACID_RANGE), Euclidean (exact within R). AgeEnvArt
hands it to age_ground.gdshader (`acid_field`), which draws the sunken channel, the glowing liquid, the stained
banks and the warning stripes, and adds the inside to GroundDetail's lane field (flat, no scatter there).
Tag 6 polygons are quicksand (M2_00's zone 118 lies on its one polygon; orange in F2; 2026-10-08): left out of the
road mask the same way and baked, in the same format, to ground_quicksand_<LEVEL>.json (`sand_field`: wet,
rippling sand with sinking tracks in age_ground.gdshader).
Godot coordinates: x = X / 16, z = -Z / 16 (WorldLoader.to_godot).
"""
import base64
import json
import os

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
REMAKE = os.path.normpath(os.path.join(HERE, "..", "..", "..", ".."))
WORLDS = os.path.join(REMAKE, "games", "age", "data", "worlds")
TEXEL = 0.5
SUB = 4             # supersampling for smooth edges
IN_M = 2.0          # inside ramp (m)
OUT_M = 1.5         # outside ramp (m)
TRACK_W = 3.2       # desert track width (m)
LEVELS = {"M1_00": "fill", "M1_01": "fill", "M2_00": "fill", "M4_01": "fill", "M4_00": "outline", "M3_00": "fill"}
ACID_TAG = 3
ACID_RANGE = 4.0    # m each side of the edge
ACID_SUB = 2        # distance computed at TEXEL / ACID_SUB
QUICKSAND_TAG = 6
FIELD_TAGS = (ACID_TAG, QUICKSAND_TAG)   # baked as distance fields, not roads


def polygons(level, tag=None):
    """The level's polygons (Godot metres) with this tag (3 acid, 6 quicksand) or, tag=None, the roads (every
    other tag)."""
    with open(os.path.join(WORLDS, level + ".json"), encoding="utf-8") as f:
        d = json.load(f)
    out = []
    for pl in d.get("polylines", []):
        pts = pl.get("points", [])
        t = int(pl.get("tag", 10))
        if len(pts) >= 3 and (t == tag if tag is not None else t not in FIELD_TAGS):
            out.append([(p[0] / 16.0, -p[1] / 16.0) for p in pts])
    return out


def _row_dist(feat):
    """Per row, the distance (pixels) to the nearest True pixel of the same row (inf if none)."""
    h, w = feat.shape
    big = np.float32(1e6)
    left = np.full(h, big, np.float32)
    d = np.empty((h, w), np.float32)
    for x in range(w):
        left = np.where(feat[:, x], 0.0, left + 1.0)
        d[:, x] = left
    right = np.full(h, big, np.float32)
    for x in range(w - 1, -1, -1):
        right = np.where(feat[:, x], 0.0, right + 1.0)
        d[:, x] = np.minimum(d[:, x], right)
    return d


def _edt(feat, k):
    """Euclidean distance (pixels) to the nearest True pixel, exact up to k pixels (larger values >= k)."""
    g2 = _row_dist(feat) ** 2
    h = feat.shape[0]
    best = g2.copy()
    for dy in range(1, k + 1):
        best[dy:] = np.minimum(best[dy:], g2[:-dy] + dy * dy)
        best[:-dy] = np.minimum(best[:-dy], g2[dy:] + dy * dy)
    return np.sqrt(best)


def bake_field(level, tag):
    polys = polygons(level, tag)
    if not polys:
        return None
    xs = [p[0] for pl in polys for p in pl]
    zs = [p[1] for pl in polys for p in pl]
    m = ACID_RANGE + 2.0
    x0, z0 = np.floor((min(xs) - m) / TEXEL) * TEXEL, np.floor((min(zs) - m) / TEXEL) * TEXEL
    w = int(np.ceil((max(xs) + m - x0) / TEXEL))
    h = int(np.ceil((max(zs) + m - z0) / TEXEL))
    px = TEXEL / ACID_SUB                     # metres per pixel
    k = 1.0 / px
    im = Image.new("L", (w * ACID_SUB, h * ACID_SUB), 0)
    dr = ImageDraw.Draw(im)
    for pl in polys:
        # pixel centres at (i + 0.5) px: shift so the polygon edge lands where the metres say
        dr.polygon([((x - x0) * k - 0.5, (z - z0) * k - 0.5) for x, z in pl], fill=255)
    inside = np.asarray(im) > 127
    kk = int(np.ceil(ACID_RANGE * k)) + 2
    d_in = _edt(~inside, kk)                  # inside pixels: distance to the nearest outside pixel
    d_out = _edt(inside, kk)
    sd = np.where(inside, d_in - 0.5, -(d_out - 0.5)) * px
    sd = sd.reshape(h, ACID_SUB, w, ACID_SUB).mean(axis=(1, 3))
    v = 0.5 + 0.5 * np.clip(sd / ACID_RANGE, -1.0, 1.0)
    data = (np.clip(v, 0, 1) * 255 + 0.5).astype(np.uint8)
    return {"texel": TEXEL, "origin": [float(x0), float(z0)], "w": w, "h": h, "range": ACID_RANGE,
            "data": base64.b64encode(data.tobytes()).decode("ascii")}


def _erode_steps(mask, n):
    """Chessboard-ish distance (in pixels, up to n) from each True pixel to the nearest False one."""
    d = np.zeros(mask.shape, np.float32)
    cur = mask.copy()
    for i in range(n):
        if not cur.any():
            break
        d += cur
        p = np.pad(cur, 1, constant_values=False)
        cur = p[1:-1, 1:-1] & p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:] \
            & p[:-2, :-2] & p[2:, 2:] & p[:-2, 2:] & p[2:, :-2]
    return d


def bake(level, style):
    polys = polygons(level)
    if not polys:
        return None
    xs = [p[0] for pl in polys for p in pl]
    zs = [p[1] for pl in polys for p in pl]
    m = 6.0
    x0, z0 = np.floor((min(xs) - m) / TEXEL) * TEXEL, np.floor((min(zs) - m) / TEXEL) * TEXEL
    w = int(np.ceil((max(xs) + m - x0) / TEXEL))
    h = int(np.ceil((max(zs) + m - z0) / TEXEL))
    k = SUB / TEXEL
    im = Image.new("L", (w * SUB, h * SUB), 0)
    dr = ImageDraw.Draw(im)
    for pl in polys:
        pts = [((x - x0) * k, (z - z0) * k) for x, z in pl]
        if style == "fill":
            dr.polygon(pts, fill=255)
        else:
            dr.line(pts + [pts[0]], fill=255, width=int(TRACK_W * k), joint="curve")
    inside = np.asarray(im) > 127
    n_in = int(IN_M * k) + 1
    n_out = int(OUT_M * k) + 1
    din = _erode_steps(inside, n_in)
    dout = _erode_steps(~inside, n_out)
    v = np.where(inside, 0.5 + 0.5 * np.minimum(din / (IN_M * k), 1.0), 0.5 - 0.5 * np.minimum(dout / (OUT_M * k), 1.0))
    v = v.reshape(h, SUB, w, SUB).mean(axis=(1, 3))
    data = (np.clip(v, 0, 1) * 255 + 0.5).astype(np.uint8)
    return {"texel": TEXEL, "origin": [float(x0), float(z0)], "w": w, "h": h, "style": style,
            "data": base64.b64encode(data.tobytes()).decode("ascii")}


def main():
    for level in LEVELS:
        for name, tag in (("acid", ACID_TAG), ("quicksand", QUICKSAND_TAG)):
            path = os.path.join(WORLDS, "ground_%s_%s.json" % (name, level))
            r = bake_field(level, tag)
            if r is None:
                if os.path.exists(path):
                    os.remove(path)
                continue
            with open(path, "w", encoding="utf-8") as f:
                json.dump(r, f)
            print(level, name, r["w"], "x", r["h"])
    for level, style in LEVELS.items():
        r = bake(level, style)
        if r is None:
            print(level, "no polygons")
            continue
        path = os.path.join(WORLDS, "ground_roads_%s.json" % level)
        with open(path, "w", encoding="utf-8") as f:
            json.dump(r, f)
        print(level, style, r["w"], "x", r["h"])


if __name__ == "__main__":
    main()
