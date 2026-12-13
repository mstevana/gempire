"""Remade art for the AGE 2D rooms (AGE art pass, 2026-10-03): high-resolution, worn and gritty versions of the
8 room backdrops and of every animation sheet, made procedurally from the original pictures (no external art):

    python games/age/rooms/make_room_art.py [M6_00 ...] [--scale=6]

Writes (remake/ relative):
  games/age/art/rooms/<level>.png           backdrop, 320*S x view_height*S RGB (the AgeRoom remade hook)
  games/age/art/rooms/sheets/<SHEET>.png    ANI sheet, 320*S x 200*S RGBA (alpha 0 = colour 0, transparent)

Composition, hotspots and animation alignment are kept exactly: every original pixel (x, y) becomes the S x S
block at (x*S, y*S); a sheet rect [l, r, t, b] becomes [l*S, (r+1)*S-1, t*S, (b+1)*S-1].

Method (all numpy / Pillow, deterministic: seeded per room):
 1. Cluster upscale (smart_upscale): the room's colours are grouped by k-means (colour + luminance) so a shape's
    shading ramp is mostly one cluster; each output pixel takes the cluster with the largest bicubic-upsampled
    (lightly blurred) membership, so outlines become smooth curves without moving edges (1-pixel details
    survive), and that cluster's own smoothed colour field (normalized convolution), so ramps and dithers
    inside a shape become gradients and nothing bleeds across shapes.
 2. Edge-aware smoothing (domain-transform recursive filter, Gastal & Oliveira 2011): the colour field is
    smoothed along the shapes with a range sigma that keeps strong edges, so the palette's banded ramps and
    the dither patterns become continuous gradients.
 3. Relief and materials: a height field from the smoothed luminance plus fine fbm gives normals lit from the
    upper left (painted shapes get bevels and surface relief); cavity grime (darker where an area is darker than
    its surroundings), water / soot streaks running down, rust and stain blotches on the unsaturated
    (metal) parts, edge wear (bright chips along shape edges), fine scratches (light scuffs and dark grooves,
    mostly on metal), dust desaturation towards the floor, film grain. Space rooms get a dense fine star field
    and faint nebulae in the black instead of grime.
 4. Animation sheets get the same treatment rect by rect (each rect cut out alone, colour 0 = transparent, with
    an anti-aliased alpha edge and the edge colours bled outwards), with the noise fields sampled at the room
    position where the rect is drawn, so a sprite's grit matches the backdrop under it and stays put from frame
    to frame.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
REMAKE = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
DATA = os.path.join(REMAKE, "games", "age", "data", "rooms", "scene")
OUT = os.path.join(REMAKE, "games", "age", "art", "rooms")
SW, SH = 320, 200

# Per-room look. grit: micro texture; grime: cavity / streak dirt; rust: blotches on metal; scratches: per
# megapixel; relief: bevel lighting; dust: desaturation towards the floor; space: star field + nebula in the
# black (0 = none); smooth: edge-aware smoothing range sigma (higher = smoother ramps); light: light direction.
ROOMS = {
    # the bar: red-lit, smoky, sticky floor, worn metal fittings
    "M6_00": {"grit": 1.0, "grime": 1.0, "rust": 0.6, "scratches": 260, "relief": 0.55, "dust": 0.35, "space": 0.0,
              "smooth": 0.10, "light": (-0.4, -0.75), "haze": (0.55, 0.12, 0.08), "haze_amt": 0.10},
    # Tekno district: industrial floor, teal metal, oily
    "M6_01": {"grit": 1.15, "grime": 1.15, "rust": 0.8, "scratches": 340, "relief": 0.6, "dust": 0.3, "space": 0.0,
              "smooth": 0.10, "light": (-0.3, -0.8), "haze": (0.2, 0.3, 0.3), "haze_amt": 0.06},
    # palace: gilded, tarnished gold, dusty marble
    "M6_02": {"grit": 0.8, "grime": 0.8, "rust": 0.25, "scratches": 160, "relief": 0.6, "dust": 0.25, "space": 0.0,
              "smooth": 0.11, "light": (-0.2, -0.85), "haze": (0.5, 0.4, 0.2), "haze_amt": 0.05},
    # interrogation cell: grimy steel, stains
    "M6_03": {"grit": 1.2, "grime": 1.25, "rust": 1.0, "scratches": 380, "relief": 0.6, "dust": 0.25, "space": 0.0,
              "smooth": 0.10, "light": (-0.1, -0.9), "haze": (0.15, 0.15, 0.13), "haze_amt": 0.06},
    # church: soot-stained stone, candle smoke
    "M6_04": {"grit": 1.05, "grime": 1.15, "rust": 0.4, "scratches": 200, "relief": 0.6, "dust": 0.3, "space": 0.0,
              "smooth": 0.10, "light": (0.0, -0.9), "haze": (0.35, 0.18, 0.08), "haze_amt": 0.07},
    # the ship's view over the sea world: water and land, little grime
    "M5_00": {"grit": 0.7, "grime": 0.45, "rust": 0.0, "scratches": 0, "relief": 0.75, "dust": 0.0, "space": 0.0,
              "smooth": 0.12, "light": (-0.6, -0.6), "haze": (0.3, 0.45, 0.5), "haze_amt": 0.05, "water": 1.0},
    # ending: deep space, the ship
    "M2_01": {"grit": 0.55, "grime": 0.5, "rust": 0.2, "scratches": 90, "relief": 0.6, "dust": 0.0, "space": 1.0,
              "smooth": 0.12, "light": (0.6, -0.6), "haze": (0.2, 0.1, 0.3), "haze_amt": 0.0},
    # death / epitaph: the planet and space
    "M9_00": {"grit": 0.6, "grime": 0.35, "rust": 0.0, "scratches": 0, "relief": 0.7, "dust": 0.0, "space": 1.0,
              "smooth": 0.12, "light": (-0.5, -0.7), "haze": (0.3, 0.15, 0.1), "haze_amt": 0.0},
}


# ------------------------------------------------------------------ basics

def dac8(v):
    v = np.asarray(v, dtype=np.int32)
    return (v << 2) | (v >> 4)


def load_rooms():
    with open(os.path.join(DATA, "room_scenes.json"), encoding="utf-8") as f:
        return json.load(f)["rooms"]


def read_idx(name):
    with open(os.path.join(DATA, name), "rb") as f:
        return np.frombuffer(f.read(), np.uint8).reshape(SH, SW)


def blur(a, r):
    """Approximate Gaussian blur (three box passes) of a 2D or 3D float array, radius r (pixels)."""
    r = int(max(1, round(r)))
    out = a.astype(np.float32)
    for _ in range(3):
        for axis in (0, 1):
            out = _box(out, r, axis)
    return out


def _box(a, r, axis):
    n = a.shape[axis]
    pad = [(0, 0)] * a.ndim
    pad[axis] = (r + 1, r)
    p = np.pad(a, pad, mode="edge")
    c = np.cumsum(p, axis=axis, dtype=np.float64)
    hi = np.take(c, np.arange(2 * r + 1, 2 * r + 1 + n), axis=axis)
    lo = np.take(c, np.arange(0, n), axis=axis)
    return ((hi - lo) / (2 * r + 1)).astype(np.float32)


def fbm(h, w, seed, base, octaves=5, gain=0.5, aspect=(1.0, 1.0)):
    """Value-noise fbm in [-1, 1] approx, feature size `base` pixels (aspect stretches x / y)."""
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w), np.float32)
    amp, tot, size = 1.0, 0.0, float(base)
    for _ in range(octaves):
        gh = max(2, int(h / (size * aspect[1])) + 3)
        gw = max(2, int(w / (size * aspect[0])) + 3)
        g = rng.random((gh, gw), dtype=np.float32) * 2.0 - 1.0
        im = Image.fromarray(g, "F").resize((w, h), Image.BICUBIC)
        out += amp * np.asarray(im, np.float32)
        tot += amp
        amp *= gain
        size *= 0.5
        if size < 1.0:
            break
    return out / tot


def lum(rgb):
    return rgb[..., 0] * 0.299 + rgb[..., 1] * 0.587 + rgb[..., 2] * 0.114


def saturation(rgb):
    mx = rgb.max(axis=-1)
    mn = rgb.min(axis=-1)
    return np.where(mx > 1e-4, (mx - mn) / np.maximum(mx, 1e-4), 0.0)


# ------------------------------------------------------------------ 1. shape upscale (clusters)

def _gauss(a, sig):
    if sig <= 0:
        return a
    r = int(math.ceil(sig * 3))
    x = np.arange(-r, r + 1)
    k = np.exp(-x * x / (2 * sig * sig))
    k /= k.sum()
    h, w = a.shape
    p = np.pad(a, r, mode="edge")
    t = sum(k[i] * p[:, i:i + w] for i in range(2 * r + 1))
    return sum(k[i] * t[i:i + h, :] for i in range(2 * r + 1)).astype(np.float32)


def _up(a, w, h):
    return np.asarray(Image.fromarray(a.astype(np.float32), "F").resize((w, h), Image.BICUBIC), np.float32)


def _kmeans(feat, wts, k, seed=1):
    rng = np.random.default_rng(seed)
    n = len(feat)
    k = min(k, n)
    c = [feat[int(np.argmax(wts))]]
    for _ in range(k - 1):
        d = np.min([((feat - ci) ** 2).sum(1) for ci in c], axis=0) * wts
        c.append(feat[rng.choice(n, p=d / d.sum())] if d.sum() > 0 else feat[0])
    c = np.array(c)
    lab = np.zeros(n, np.int32)
    for _ in range(30):
        lab = np.argmin(((feat[:, None, :] - c[None]) ** 2).sum(2), 1)
        for j in range(k):
            mk = lab == j
            if mk.any():
                c[j] = (feat[mk] * wts[mk, None]).sum(0) / wts[mk].sum()
    return lab


def smart_upscale(idx, pal, s, transparent=False, k=24, sp=0.7, sc=0.6, sharp=0.5):
    """Cluster upscale: the colours used are grouped into k clusters (k-means on colour + luminance: an object's
    shading ramp mostly stays one cluster, outlines / other objects are others; colour 0 is its own cluster on a
    transparent sheet). Every output pixel takes the cluster with the largest bicubic-upsampled membership (the
    membership blurred by `sp` source pixels, mixed with the sharp one by `sharp` so 1-pixel details survive:
    smooth contours without moving edges) and that cluster's colour field (normalized convolution blurred by
    `sc`: ramps and dithers inside a shape become smooth gradients, nothing bleeds across clusters).
    Returns (rgb (h*s, w*s, 3) 0..1, cluster map, transparent cluster id or -1)."""
    h, w = idx.shape
    H, W = h * s, w * s
    used, cnt = np.unique(idx, return_counts=True)
    zero_cl = -1
    if transparent and used[0] == 0:
        used, cnt = used[1:], cnt[1:]
    cmap = np.zeros(256, np.int32)
    if len(used):
        rgb = pal[used].astype(np.float32) / 255.0
        feat = np.concatenate([rgb, lum(rgb)[:, None] * 1.5], 1)
        cmap[used] = _kmeans(feat, cnt.astype(np.float64), k)
    if transparent:
        zero_cl = int(cmap.max()) + 1
        cmap[0] = zero_cl
    C = cmap[idx]
    src = pal[idx].astype(np.float32) / 255.0
    best = np.full((H, W), -9.0, np.float32)
    out = np.zeros((H, W, 3), np.float32)
    lab = np.zeros((H, W), np.int16)
    for c in np.unique(C):
        mk = (C == c).astype(np.float32)
        P = _up(_gauss(mk, sp) * (1 - sharp) + mk * sharp, W, H)
        u = P > best
        if not u.any():
            continue
        den = _up(_gauss(mk, sc), W, H)
        num = np.stack([_up(_gauss(src[..., i] * mk, sc), W, H) for i in range(3)], -1)
        col = num / np.maximum(den, 1e-3)[..., None]
        best = np.where(u, P, best)
        out = np.where(u[..., None], col, out)
        lab = np.where(u, c, lab).astype(np.int16)
    return np.clip(out, 0.0, 1.0), lab, zero_cl


# ------------------------------------------------------------------ 2. edge-aware smoothing

def rf_smooth(img, guide, sigma_s, sigma_r, iters=3):
    """Domain-transform recursive filter: smooths `img` (h, w, c) along the shapes of `guide` (h, w, g)."""
    img = img.astype(np.float32).copy()
    dx = np.abs(np.diff(guide, axis=1)).sum(axis=-1)
    dy = np.abs(np.diff(guide, axis=0)).sum(axis=-1)
    dhdx = np.ones(guide.shape[:2], np.float32)
    dvdy = np.ones(guide.shape[:2], np.float32)
    dhdx[:, 1:] += sigma_s / sigma_r * dx
    dvdy[1:, :] += sigma_s / sigma_r * dy
    n = iters
    for i in range(n):
        sh = sigma_s * math.sqrt(3) * 2 ** (n - (i + 1)) / math.sqrt(4 ** n - 1)
        a = math.exp(-math.sqrt(2) / sh)
        vx = np.power(a, dhdx)
        vy = np.power(a, dvdy)
        _rf_pass(img, vx)
        img = img.transpose(1, 0, 2).copy()
        _rf_pass(img, vy.T.copy())
        img = img.transpose(1, 0, 2).copy()
    return img


def _rf_pass(img, v):
    w = img.shape[1]
    for x in range(1, w):
        img[:, x] += v[:, x:x + 1] * (img[:, x - 1] - img[:, x])
    for x in range(w - 2, -1, -1):
        img[:, x] += v[:, x + 1:x + 2] * (img[:, x + 1] - img[:, x])


def _bilinear(img, x, y):
    h, w = img.shape[:2]
    x = np.clip(x, 0, w - 1.001)
    y = np.clip(y, 0, h - 1.001)
    x0 = x.astype(np.int32)
    y0 = y.astype(np.int32)
    fx = (x - x0)[..., None]
    fy = (y - y0)[..., None]
    return (img[y0, x0] * (1 - fx) + img[y0, x0 + 1] * fx) * (1 - fy) +         (img[y0 + 1, x0] * (1 - fx) + img[y0 + 1, x0 + 1] * fx) * fy


def aniso_smooth(img, guide_l, s, length=1.7, iters=2):
    """De-jagging: a line-integral blur along the local edge direction (structure tensor of the luminance,
    weighted by its coherence), so the staircases of the pixel art's diagonals and curves become straight /
    curved edges while nothing is blurred across an edge. `img` (h, w, c) any channels (alpha included)."""
    h, w = img.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    for _ in range(iters):
        L = blur(guide_l(img), max(1, s // 4))
        gy, gx = np.gradient(L)
        jxx, jxy, jyy = blur(gx * gx, s), blur(gx * gy, s), blur(gy * gy, s)
        tr = jxx + jyy
        det = np.sqrt((jxx - jyy) ** 2 + 4 * jxy ** 2)
        coh = np.where(tr > 1e-8, det / np.maximum(tr, 1e-8), 0.0) ** 2
        th = 0.5 * np.arctan2(2 * jxy, jxx - jyy) + math.pi / 2
        tx, ty = np.cos(th), np.sin(th)
        n = max(1, int(length * s))
        acc = np.zeros_like(img)
        ws = 0.0
        for i in range(-n, n + 1):
            wgt = math.exp(-(i / (n * 0.6)) ** 2)
            acc += wgt * _bilinear(img, xx + tx * i, yy + ty * i)
            ws += wgt
        k = coh[..., None]
        img = img * (1 - k) + (acc / ws) * k
    return img


def unsharp(rgb, r, amount):
    return np.clip(rgb + amount * (rgb - blur(rgb, r)), 0.0, 1.0)


# ------------------------------------------------------------------ 3. relief and materials

class Fields:
    """Room-sized noise fields (at output resolution), sampled by the backdrop and by every sheet rect."""

    def __init__(self, w, h, seed, cfg, s):
        self.w, self.h, self.s = w, h, s
        self.fine = fbm(h, w, seed + 1, 2.2 * s / 6, octaves=3)
        self.mid = fbm(h, w, seed + 2, 7.0 * s / 6, octaves=4)
        self.blot = fbm(h, w, seed + 3, 30.0 * s / 6, octaves=4)
        self.streak = fbm(h, w, seed + 4, 18.0 * s / 6, octaves=3, aspect=(0.18, 3.0))
        self.grain = np.random.default_rng(seed + 5).normal(0.0, 1.0, (h, w)).astype(np.float32)
        self.scr_light, self.scr_dark = _scratches(w, h, seed + 6, int(cfg["scratches"] * w * h / 1e6), s)
        self.stars = _stars(w, h, seed + 7, s) if cfg["space"] > 0 else None
        self.nebula = fbm(h, w, seed + 8, 60.0 * s / 6, octaves=5) if cfg["space"] > 0 else None
        self.ripple = fbm(h, w, seed + 9, 6.0 * s / 6, octaves=3, aspect=(2.5, 0.5)) if cfg.get("water") else None

    def crop(self, name, x, y, w, h):
        a = getattr(self, name)
        if a is None:
            return None
        out = np.zeros((h, w) + a.shape[2:], np.float32)
        x0, y0 = max(0, x), max(0, y)
        x1, y1 = min(self.w, x + w), min(self.h, y + h)
        if x1 > x0 and y1 > y0:
            out[y0 - y:y1 - y, x0 - x:x1 - x] = a[y0:y1, x0:x1]
        return out


def _scratches(w, h, seed, count, s):
    rng = np.random.default_rng(seed)
    k = 2
    light = Image.new("L", (w * k, h * k), 0)
    dark = Image.new("L", (w * k, h * k), 0)
    dl, dd = ImageDraw.Draw(light), ImageDraw.Draw(dark)
    for i in range(count):
        x, y = rng.random() * w * k, rng.random() * h * k
        # clustered directions: mostly near-horizontal scuffs, some diagonals
        ang = rng.normal(0.0, 0.35) + (math.pi / 4 if rng.random() < 0.3 else 0.0) * rng.choice([-1, 1])
        ln = (rng.random() ** 2 * 7 + 1.0) * s * k
        segs = rng.integers(1, 4)
        pts = [(x, y)]
        for _ in range(segs):
            ang += rng.normal(0, 0.12)
            x += math.cos(ang) * ln / segs
            y += math.sin(ang) * ln / segs
            pts.append((x, y))
        val = int(90 + rng.random() * 165)
        width = 1 if rng.random() < 0.8 else 2
        (dl if rng.random() < 0.6 else dd).line(pts, fill=val, width=width)
    light = np.asarray(light.resize((w, h), Image.BOX), np.float32) / 255.0
    dark = np.asarray(dark.resize((w, h), Image.BOX), np.float32) / 255.0
    return light, dark


def _stars(w, h, seed, s):
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w, 3), np.float32)
    n = int(w * h / 900)
    xs = rng.random(n) * w
    ys = rng.random(n) * h
    mag = rng.random(n) ** 4
    tint = rng.random(n)
    yy, xx = np.mgrid[-3:4, -3:4].astype(np.float32)
    for x, y, m, t in zip(xs, ys, mag, tint):
        ix, iy = int(x), int(y)
        if ix < 3 or iy < 3 or ix >= w - 3 or iy >= h - 3:
            continue
        r = 0.45 + m * 0.9 * s / 6
        g = np.exp(-(((xx - (x - ix)) ** 2 + (yy - (y - iy)) ** 2) / (2 * r * r)))
        col = np.array([0.75 + 0.25 * t, 0.8, 1.0 - 0.3 * t], np.float32) * (0.25 + 0.95 * m)
        out[iy - 3:iy + 4, ix - 3:ix + 4] += g[..., None] * col
    return out


def finish(rgb, lab, alpha, f, cfg, ox, oy, s, seed):
    """Relief, grime, rust, wear, scratches, dust, grain on `rgb` (h, w, 3 in 0..1); (ox, oy) = where this piece
    lies in the room (output pixels) for the shared noise fields; alpha None for a backdrop."""
    h, w, _ = rgb.shape
    c = lambda n: f.crop(n, ox, oy, w, h)
    fine, mid, blot, streak, grain = c("fine"), c("mid"), c("blot"), c("streak"), c("grain")
    L = lum(rgb)
    sat = saturation(rgb)
    metal = np.clip((1.0 - sat * 1.6), 0.0, 1.0) * np.clip(L * 3.0, 0.0, 1.0)

    # relief: height from the smoothed luminance, fine bumps; lit from cfg.light
    hgt = blur(L, 0.8 * s) * 3.0 * s / 6 + (mid * 0.35 + fine * 0.12) * cfg["grit"] * s / 6
    gy, gx = np.gradient(hgt)
    nz = np.ones_like(gx)
    nrm = np.sqrt(gx * gx + gy * gy + nz)
    lx, ly = cfg["light"]
    lz = 0.6
    ll = math.sqrt(lx * lx + ly * ly + lz * lz)
    ndl = (-gx * lx / ll - gy * ly / ll + lz / ll) / nrm
    shade = 1.0 + cfg["relief"] * (ndl - lz / ll) * 1.4
    rgb = rgb * np.clip(shade, 0.55, 1.6)[..., None]

    # cavity grime: darker where the area is darker than its surroundings, broken by noise
    g = cfg["grime"]
    cav = np.clip(blur(L, 10 * s / 6) - blur(L, 2 * s / 6), 0.0, 0.5) * 2.0
    dirt = cav * (0.6 + 0.4 * (mid * 0.5 + 0.5))
    rgb = rgb * (1.0 - 0.45 * g * dirt)[..., None]
    # streaks running down (soot, water), on everything a little and on metal more
    st = np.clip(streak * 1.6 - 0.15, 0.0, 1.0) * (0.35 + 0.65 * metal)
    rgb = rgb * (1.0 - 0.22 * g * st)[..., None]
    # blotchy stains / grime patches
    bl = np.clip(blot * 2.2 - 0.25, 0.0, 1.0)
    rgb = rgb * (1.0 - 0.18 * g * bl * (0.5 + 0.5 * (fine * 0.5 + 0.5)))[..., None]
    # rust on metal
    if cfg["rust"] > 0:
        rs = np.clip((blot * 0.6 + mid * 0.6) * 2.5 - 0.55, 0.0, 1.0) * metal * cfg["rust"]
        rust_col = np.array([0.42, 0.22, 0.1], np.float32)
        rgb = rgb * (1 - 0.55 * rs[..., None]) + rust_col * (0.55 * rs[..., None]) * (0.6 + 0.4 * (fine[..., None] * 0.5 + 0.5))
    # edge wear: bright chips along shape edges on lit parts
    if lab is not None:
        edge = np.zeros(lab.shape, np.float32)
        edge[:, 1:] += lab[:, 1:] != lab[:, :-1]
        edge[1:, :] += lab[1:, :] != lab[:-1, :]
        edge = np.clip(blur(edge, 1), 0.0, 1.0)
        chips = edge * np.clip(fine * 2.0 + mid, 0.0, 1.0) * np.clip(L * 2.0, 0.0, 1.0) * metal
        rgb = rgb + 0.22 * cfg["grit"] * chips[..., None] * (np.array([1.0, 0.97, 0.9], np.float32) - rgb)
    # scratches
    sl, sd = c("scr_light"), c("scr_dark")
    sm = 0.35 + 0.65 * metal
    rgb = rgb + (0.28 * sl * sm)[..., None] * (np.array([0.95, 0.93, 0.88], np.float32) - rgb)
    rgb = rgb * (1.0 - 0.3 * sd * sm)[..., None]
    # micro texture
    rgb = rgb * (1.0 + cfg["grit"] * (0.07 * fine + 0.05 * mid))[..., None]
    # water ripples / glints
    rip = c("ripple")
    if rip is not None:
        blue = np.clip((rgb[..., 2] - rgb[..., 0]) * 4.0, 0.0, 1.0) * np.clip(1.2 - sat, 0, 1)
        rgb = rgb * (1.0 + 0.12 * rip * blue)[..., None] + (np.clip(rip - 0.45, 0, 1) * 0.5 * blue)[..., None]
    # dust towards the floor: desaturate and lighten a little
    if cfg["dust"] > 0:
        fy = (np.arange(h, dtype=np.float32) + oy) / f.h
        dm = np.clip((fy - 0.55) / 0.45, 0, 1)[:, None] * cfg["dust"] * (0.5 + 0.5 * (blot * 0.5 + 0.5))
        L2 = lum(rgb)[..., None]
        dust_col = np.array([0.42, 0.38, 0.33], np.float32)
        rgb = rgb + dm[..., None] * 0.5 * ((L2 * 0.6 + dust_col * 0.4) - rgb)
    # atmosphere: a faint haze tint in the darks (smoke, light scattering)
    if cfg["haze_amt"] > 0:
        hz = np.array(cfg["haze"], np.float32)
        rgb = rgb + cfg["haze_amt"] * (1.0 - lum(rgb))[..., None] * hz * (0.6 + 0.4 * (blot[..., None] * 0.5 + 0.5))
    # space: stars and nebula in the black
    if cfg["space"] > 0:
        dark = np.clip(1.0 - lum(rgb) * 8.0, 0.0, 1.0)
        neb = c("nebula")
        nb = np.clip(neb * 1.8 - 0.1, 0.0, 1.0) ** 2
        nc = np.stack([0.18 + 0.1 * mid, 0.07 + 0.04 * fine, 0.3 + 0.1 * mid], axis=-1)
        rgb = rgb + (dark * nb * 0.35 * cfg["space"])[..., None] * nc
        rgb = rgb + dark[..., None] * c("stars") * cfg["space"]
    # film grain
    rgb = rgb + (grain * 0.012 * (0.5 + cfg["grit"] * 0.5))[..., None]
    return np.clip(rgb, 0.0, 1.0)


# ------------------------------------------------------------------ pipeline

def remake_picture(idx, pal, cfg, s, f, ox=0, oy=0, transparent=False, seed=0):
    """idx (h, w) -> (rgb (h*s, w*s, 3) float, alpha or None)."""
    rgb, lab, zero_cl = smart_upscale(idx, pal, s, transparent)
    alpha = None
    guide = rgb.copy()
    if transparent:
        alpha = (lab != zero_cl).astype(np.float32)
        guide = np.concatenate([rgb, alpha[..., None] * 4.0], axis=-1)
    sm = rf_smooth(rgb, guide, sigma_s=1.5 * s, sigma_r=cfg["smooth"])
    rgb = sm * 0.6 + rgb * 0.4
    # de-jag along the edges (alpha too), then restore the crispness across them
    if transparent:
        ra = aniso_smooth(np.concatenate([rgb, alpha[..., None]], -1), lambda a: lum(a[..., :3]) + a[..., 3] * 0.5, s)
        rgb, alpha = ra[..., :3], np.clip((ra[..., 3] - 0.5) * 2.5 + 0.5, 0.0, 1.0)
    else:
        rgb = aniso_smooth(rgb, lum, s)
    rgb = unsharp(rgb, s * 0.5, 0.55)
    rgb = finish(rgb, lab, alpha, f, cfg, ox, oy, s, seed)
    if transparent:
        # colours bled outwards under the soft edge
        solid = (alpha > 0.5).astype(np.float32)
        wsum = blur(solid, 3)[..., None]
        bled = blur(rgb * solid[..., None], 3) / np.maximum(wsum, 1e-4)
        rgb = np.where(solid[..., None] > 0, rgb, bled)
    return rgb, alpha


def rect_positions(room):
    """(sheet slot, rect index) -> the first room position where a frame draws it."""
    pos = {}
    for layer in room["layers"]:
        for fr in layer["frames"]:
            for p in fr:
                pos.setdefault((int(p[0]), int(p[1])), (int(p[2]), int(p[3])))
    return pos


def make_room(lv, room, s):
    cfg = ROOMS[lv]
    seed = sum(ord(ch) * (i + 1) for i, ch in enumerate(lv)) * 1009
    pal = dac8(np.array(room["palette6"], np.int32)).astype(np.uint8)
    h = int(room["view_height"])
    f = Fields(SW * s, max(h, 1) * s, seed, cfg, s)
    os.makedirs(os.path.join(OUT, "sheets"), exist_ok=True)
    idx = read_idx(room["backdrop"])
    rgb, _ = remake_picture(idx[:h], pal, cfg, s, f, seed=seed)
    Image.fromarray((rgb * 255.0 + 0.5).astype(np.uint8)).save(os.path.join(OUT, "%s.png" % lv), optimize=True)
    print(lv, "backdrop", rgb.shape[1], "x", rgb.shape[0])
    pos = rect_positions(room)
    for slot, sheet in room["sheets"].items():
        sidx = read_idx(sheet["file"])
        out = np.zeros((SH * s, SW * s, 4), np.uint8)
        for ri, r in enumerate(sheet["rects_lrtb"]):
            l, rr, t, b = (int(v) for v in r)
            if l < 0 or rr < l or b < t:
                continue
            pad = 3
            crop = np.zeros((b - t + 1 + 2 * pad, rr - l + 1 + 2 * pad), np.uint8)
            crop[pad:-pad, pad:-pad] = sidx[t:b + 1, l:rr + 1]
            at = pos.get((int(slot), ri), (l, t))
            # noise sampled where the rect is drawn in the room (crop origin = draw origin - pad)
            crgb, ca = remake_picture(crop, pal, cfg, s, f, (at[0] - pad) * s, (at[1] - pad) * s, True, seed)
            inner = (slice(pad * s, -pad * s), slice(pad * s, -pad * s))
            px = np.concatenate([crgb[inner], ca[inner][..., None]], axis=-1)
            # pasted alpha-over (rects may overlap), keeping each rect's own pixels inside its rect
            dst = out[t * s:(b + 1) * s, l * s:(rr + 1) * s].astype(np.float32) / 255.0
            a = px[..., 3:4]
            col = px[..., :3] * a + dst[..., :3] * dst[..., 3:4] * (1 - a)
            na = a + dst[..., 3:4] * (1 - a)
            col = np.where(na > 1e-4, col / np.maximum(na, 1e-4), 0.0)
            out[t * s:(b + 1) * s, l * s:(rr + 1) * s] = (np.concatenate([col, na], -1) * 255 + 0.5).astype(np.uint8)
        Image.fromarray(out, "RGBA").save(os.path.join(OUT, "sheets", "%s.png" % sheet["name"]), optimize=True)
        print(lv, "sheet", sheet["name"], len(sheet["rects_lrtb"]), "rects")


def main():
    s = 6
    only = []
    for a in sys.argv[1:]:
        if a.startswith("--scale="):
            s = int(a[8:])
        else:
            only.append(a.upper())
    rooms = load_rooms()
    for lv in ROOMS:
        if only and lv not in only:
            continue
        make_room(lv, rooms[lv], s)


if __name__ == "__main__":
    main()
